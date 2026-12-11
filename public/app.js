const state = {
  user: null,
  csrfToken: "",
  page: "home",
  authMode: "login",
  adminTab: "overview",
  manageResource: "operators",
  operators: [],
  routes: [],
  buses: [],
  fares: [],
  stops: [],
  routeStops: [],
  adminRoutes: [],
  trackLookup: null,
  connection: false,
};

const isGitHubPages = location.hostname === "nsu-cse311-team-06.github.io";
const lookupPromises = { routeData: null, fares: null, buses: null, stops: null };
const requestedAuthMode = new URLSearchParams(location.search).get("auth");
if (requestedAuthMode === "login" || requestedAuthMode === "register") {
  state.page = "auth";
  state.authMode = requestedAuthMode;
}

const resourceConfig = {
  operators: {
    label: "Operators",
    singular: "operator",
    columns: ["operator_name", "license_no", "contact_phone", "status", "bus_count"],
    fields: [
      { key: "operator_name", label: "Operator name", required: true, maxLength: 100 },
      { key: "license_no", label: "Operator licence number", required: true, maxLength: 50 },
      { key: "contact_phone", label: "Contact phone", type: "tel", maxLength: 15 },
      { key: "status", label: "Status", type: "select", options: ["Active", "Suspended"] },
    ],
  },
  routes: {
    label: "Routes",
    singular: "route",
    columns: ["route_name", "origin", "destination", "stop_count", "active_fare_count", "required_fare_count", "missing_pair_count", "readiness"],
    description: "A route is a draft until it has at least two stops in order and an active fare for every downstream stop pair. Draft routes are hidden from passenger fare lookup.",
    fields: [
      { key: "route_name", label: "Route name", required: true, maxLength: 100 },
      { key: "origin", label: "Origin", required: true, maxLength: 100 },
      { key: "destination", label: "Destination", required: true, maxLength: 100 },
    ],
  },
  stops: {
    label: "Stops",
    singular: "stop",
    columns: ["stop_name", "area", "route_count"],
    fields: [
      { key: "stop_name", label: "Stop name", required: true, maxLength: 100 },
      { key: "area", label: "Area", maxLength: 100 },
    ],
  },
  buses: {
    label: "Buses",
    singular: "bus",
    columns: ["operator_name", "bus_number", "bus_type"],
    description: "Register each vehicle separately so passengers can select the actual bus they travelled on.",
    fields: [
      { key: "bus_number", label: "Registration number", required: true, maxLength: 20 },
      { key: "bus_type", label: "Bus type", maxLength: 30 },
      { key: "operator_id", label: "Operator", type: "lookup", lookup: "operators", valueKey: "operator_id", textKey: "operator_name", required: true },
    ],
  },
  fares: {
    label: "Fares",
    singular: "fare record",
    columns: ["route_name", "boarding_stop", "destination_stop", "approved_fare", "effective_from", "effective_to"],
    description: "Add an active fare for every downstream boarding and destination stop pair. Only complete routes appear in passenger lookup.",
    fields: [
      { key: "route_id", label: "Route", type: "lookup", lookup: "routes", valueKey: "route_id", textKey: "route_name", required: true },
      { key: "from_stop_id", label: "Boarding stop", type: "route-stop", role: "boarding", required: true },
      { key: "to_stop_id", label: "Destination stop", type: "route-stop", role: "destination", required: true },
      { key: "approved_fare", label: "Fare amount (BDT)", type: "number", min: "0", step: "0.01", required: true },
      { key: "effective_from", label: "Effective from", type: "date", required: true },
      { key: "effective_to", label: "Effective to", type: "date" },
    ],
  },
  "route-stops": {
    label: "Route stops",
    singular: "route stop",
    columns: ["route_name", "stop_name", "stop_order"],
    description: "Add every stop in travel order. A route needs at least two stops, then an active fare for each downstream stop pair, before passengers can use it.",
    fields: [
      { key: "route_id", label: "Route", type: "lookup", lookup: "routes", valueKey: "route_id", textKey: "route_name", required: true },
      { key: "stop_id", label: "Stop", type: "lookup", lookup: "stops", valueKey: "stop_id", textKey: "stop_name", required: true },
      { key: "stop_order", label: "Sequence number", type: "number", min: "1", step: "1", required: true },
    ],
  },
};

const $ = (selector, root = document) => root.querySelector(selector);
const app = $("#app");

function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (character) => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#39;",
  })[character]);
}

function money(value) {
  return `৳${Number(value || 0).toLocaleString("en-BD", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
}

function displayIdentifier(value) {
  const identifier = String(value || "").trim();
  return identifier.startsWith("UNVERIFIED-") ? "Not verified" : identifier;
}

function busLabel(bus) {
  const registration = displayIdentifier(bus.bus_number);
  const type = String(bus.bus_type || "").trim();
  const details = [registration, type].filter(Boolean).join(" · ");
  const operator = String(bus.operator_name || "Operator").trim();
  return `${details || "Bus"} — ${operator}`;
}

function routeLabel(route) {
  const origin = String(route.origin || "").trim();
  const destination = String(route.destination || "").trim();
  const routeName = String(route.route_name || "").trim()
    .replace(/^\s*A-\d{2,4}\s+No\.\s*/i, "")
    .replace(/\s*\[source\s+\d+\]\s*$/i, "")
    .replace(/\s*\([^)]*(?:\d|n\/a)[^)]*\)\s*$/i, "");
  if (!origin || !destination) return routeName || "Unnamed route";
  const normalizedName = routeName.toLowerCase();
  const originName = origin.split("(")[0].trim().toLowerCase();
  if (normalizedName.includes(originName) && normalizedName.includes(destination.toLowerCase())) {
    return routeName;
  }
  return routeName ? `${routeName} | ${origin} \u2192 ${destination}` : `${origin} \u2192 ${destination}`;
}

function localDate() {
  const date = new Date();
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
}

function announce(message, isError = false) {
  const toast = $("#toast");
  toast.textContent = message;
  toast.classList.toggle("error", isError);
  window.clearTimeout(announce.timer);
  window.clearTimeout(announce.exitTimer);

  const alreadyVisible = !toast.hidden && toast.classList.contains("toast-visible");
  toast.hidden = false;
  if (!alreadyVisible) {
    toast.classList.remove("toast-visible");
    void toast.offsetWidth;
    toast.classList.add("toast-visible");
  }

  announce.timer = window.setTimeout(() => {
    toast.classList.remove("toast-visible");
    announce.exitTimer = window.setTimeout(() => {
      if (!toast.classList.contains("toast-visible")) toast.hidden = true;
    }, 210);
  }, 4200);
}

async function request(path, options = {}) {
  const headers = { ...(options.headers || {}) };
  const [endpoint, query = ""] = path.split("?", 2);
  if (state.csrfToken && !["GET", "HEAD"].includes((options.method || "GET").toUpperCase())) {
    headers["X-CSRF-Token"] = state.csrfToken;
  }
  if (options.body && !(options.body instanceof FormData)) {
    headers["Content-Type"] = "application/json";
    options.body = JSON.stringify(options.body);
  }

  let response;
  try {
    response = await fetch(`api.php?path=${encodeURIComponent(endpoint)}${query ? `&${query}` : ""}`, {
      credentials: "same-origin",
      ...options,
      headers,
    });
  } catch {
    throw new Error(isGitHubPages
      ? "The database-backed app is unavailable. Open the live Fareline site and try again."
      : "The PHP server could not be reached. Start XAMPP Apache and MySQL, then refresh.");
  }

  if (!response.headers.get("content-type")?.includes("application/json")) {
    throw new Error(isGitHubPages
      ? "GitHub Pages is a static preview. Open live Fareline for database features."
      : "The PHP API returned an unexpected response. Check the server and try again.");
  }
  const data = await response.json();
  if (!response.ok) {
    if (response.status === 401 && state.user) {
      state.user = null;
      renderAccount();
    }
    throw new Error(data.error || "The request could not be completed.");
  }
  return data;
}

async function loadLookups() {
  if (!lookupPromises.routeData) {
    lookupPromises.routeData = Promise.all([
      request("routes"),
      request("route-stops"),
    ]).then(([routes, routeStops]) => {
      state.routes = routes.items;
      state.routeStops = routeStops.items;
      return true;
    }).catch((error) => {
      lookupPromises.routeData = null;
      throw error;
    });
  }
  return lookupPromises.routeData;
}

async function loadFares() {
  if (!lookupPromises.fares) {
    lookupPromises.fares = request("fares").then(({ items }) => {
      state.fares = items;
      return items;
    }).catch((error) => {
      lookupPromises.fares = null;
      throw error;
    });
  }
  return lookupPromises.fares;
}

async function loadBuses() {
  if (!lookupPromises.buses) {
    lookupPromises.buses = request("buses").then(({ items }) => {
      state.buses = items;
      return items;
    }).catch((error) => {
      lookupPromises.buses = null;
      throw error;
    });
  }
  return lookupPromises.buses;
}

async function loadStops() {
  if (!lookupPromises.stops) {
    lookupPromises.stops = request("stops").then(({ items }) => {
      state.stops = items;
      return items;
    }).catch((error) => {
      lookupPromises.stops = null;
      throw error;
    });
  }
  return lookupPromises.stops;
}

async function refreshLookupsAfterManage(resource) {
  // Refresh only lookup data affected by the saved record.
  if (resource === "operators" || resource === "buses") {
    state.buses = (await request("buses")).items;
  } else if (resource === "routes") {
    state.routes = (await request("routes")).items;
  } else if (resource === "stops") {
    const [stops, routeStops] = await Promise.all([request("stops"), request("route-stops")]);
    state.stops = stops.items;
    state.routeStops = routeStops.items;
  } else if (resource === "fares") {
    // The admin table reloads its own rows. Refresh the passenger catalogue only
    // when Fare lookup is next opened, not during an administrator save.
    lookupPromises.fares = null;
    state.fares = [];
  } else if (resource === "route-stops") {
    const [routes, routeStops] = await Promise.all([request("routes"), request("route-stops")]);
    state.routes = routes.items;
    state.routeStops = routeStops.items;
  }
}

function renderAccount() {
  const name = $("#accountName");
  const button = $("#accountButton");
  const createButton = $("#createAccountButton");
  name.textContent = state.user ? `${state.user.full_name} · ${state.user.role}` : "";
  button.textContent = state.user ? "Sign out" : "Sign in";
  createButton.hidden = Boolean(state.user);
  document.querySelectorAll(".signed-in-only").forEach((item) => { item.hidden = !state.user; });
  document.querySelectorAll(".admin-only").forEach((item) => { item.hidden = state.user?.role !== "Admin"; });
}

function setConnection(connected, message = "") {
  state.connection = connected;
  const banner = $("#connectionBanner");
  banner.hidden = !message;
  banner.textContent = message;
}

function updateNavigationState() {
  document.querySelectorAll(".main-nav [data-page]").forEach((item) => {
    const current = item.dataset.page === state.page;
    item.classList.toggle("active", current);
    if (current) item.setAttribute("aria-current", "page");
    else item.removeAttribute("aria-current");
  });
}

function setPage(page) {
  // Page changes must start at the top; otherwise the sticky, wrapped tablet header can cover page controls.
  window.scrollTo(0, 0);
  if (page !== "track") state.trackLookup = null;
  state.page = page;
  document.querySelectorAll("[data-page]").forEach((button) => {
    button.classList.toggle("active", button.dataset.page === page);
  });
  updateNavigationState();
  render();
}

function homePage() {
  const routeCount = state.routes.length;
  const readyRouteIds = new Set(state.routes.map((route) => Number(route.route_id)));
  const passengerRouteStops = state.routeStops.filter((item) => readyRouteIds.has(Number(item.route_id)));
  const stopCount = new Set(passengerRouteStops.map((item) => Number(item.stop_id))).size;
  const routeStopMap = new Map();
  state.routeStops.forEach((item) => {
    if (!routeStopMap.has(Number(item.route_id))) routeStopMap.set(Number(item.route_id), []);
    routeStopMap.get(Number(item.route_id)).push(item.stop_name);
  });
  const visibleRouteStopCount = passengerRouteStops.length;
  const visibleRoutes = state.routes.slice(0, 12);
  const routeRows = visibleRoutes.map((route) => {
    const sequence = (routeStopMap.get(Number(route.route_id)) || []).join(" → ");
    return '<tr><td><strong>' + escapeHtml(routeLabel(route)) + '</strong></td>' +
      '<td>' + escapeHtml(sequence || "Stop sequence not returned by API") + '</td></tr>';
  }).join("") || '<tr><td colspan="2">No route records were returned by the database.</td></tr>';
  const fareMessage = state.fares.length
    ? "Approved fares are loaded from the database. Choose a route and stop pair in Fare lookup to check the exact amount."
    : lookupPromises.fares
      ? "No active full-route fare records were returned by the database."
      : "Active approved fares are loaded when you open Fare lookup.";
  return [
    '<section class="hero">',
      '<div class="hero-copy">',
        '<p class="eyebrow">Dhaka · Public transport</p>',
        '<h1>Know the route. Verify the fare.</h1>',
        '<p>Browse database-listed Dhaka bus routes and stop sequences. Fare and vehicle details are shown only when supported by database records.</p>',
        '<button class="button" data-page="fares">View fare records →</button>',
      '</div>',
      '<div class="hero-art" aria-hidden="true">',
        '<div class="route-line"></div>',
        '<div class="route-dot dot-one"></div><div class="route-dot dot-two"></div><div class="route-dot dot-three"></div>',
        '<div class="ticket">',
          '<div class="ticket-label">Live database catalogue</div>',
          '<div class="ticket-amount">' + routeCount + '</div>',
          '<div class="ticket-route"><span></span><strong>Dhaka routes</strong><span>' + stopCount + ' stops</span></div>',
        '</div>',
      '</div>',
    '</section>',
    '<section class="feature-grid">',
      '<article class="feature-card"><span class="feature-icon">01</span><h3>' + routeCount + ' route listings</h3><p>Route records returned by the database.</p></article>',
      '<article class="feature-card"><span class="feature-icon">02</span><h3>' + stopCount + ' stop labels</h3><p>Distinct stop records returned by the database.</p></article>',
      '<article class="feature-card"><span class="feature-icon">03</span><h3>' + visibleRouteStopCount.toLocaleString("en-BD") + ' route-stop links</h3><p>Ordered stop membership returned by the database.</p></article>',
    '</section>',
    '<section class="panel" style="margin-top:18px">',
      '<div class="section-heading"><div><p class="eyebrow eyebrow-dark">Dhaka route catalogue</p><h2>Routes and their stop sequences</h2></div><span class="form-hint">' + (state.connection ? "Live database" : "Database unavailable") + '</span></div>',
      '<p class="muted">Showing ' + Math.min(visibleRoutes.length, 12) + ' of ' + routeCount + ' route listings. Only records returned by the database are displayed. The admin Route stops table contains the full ordered sequence for every route.</p>',
      '<div class="table-wrap"><table><thead><tr><th>Journey</th><th>Ordered stops</th></tr></thead><tbody>',
        routeRows,
      '</tbody></table></div>',
      '<p class="form-hint">Fare amounts and their effective dates are retrieved from approved MySQL fare records. Use Fare lookup to retrieve the stored amount for a specific route segment.</p>',
      '<p class="form-hint">' + escapeHtml(fareMessage) + '</p>',
    '</section>',
    '<section class="callout"><div><h3>Report a fare dispute</h3><p>Passenger complaints and evidence must be submitted by the people involved.</p></div><button class="button button-dark" data-page="file">File a dispute</button></section>',
  ].join("");
}

function pageHead(kicker, title, description) {
  return `<div class="page-head"><p class="eyebrow">${escapeHtml(kicker)}</p><h1>${escapeHtml(title)}</h1><p>${escapeHtml(description)}</p></div>`;
}

function selectOptions(items, valueKey, textKey, placeholder) {
  return `<option value="">${escapeHtml(placeholder)}</option>${items.map((item) => {
    const label = textKey === "route_name" ? routeLabel(item) : item[textKey];
    return `<option value="${escapeHtml(item[valueKey])}">${escapeHtml(label)}</option>`;
  }).join("")}`;
}

function fareLookupPage() {
  const routeId = $("#lookupRoute")?.value || "";
  const routeSequence = state.routeStops
    .filter((stop) => String(stop.route_id) === routeId)
    .sort((a, b) => Number(a.stop_order) - Number(b.stop_order));
  const origins = uniqueBy(routeSequence, "stop_id", "stop_name");
  const boardingId = $("#lookupFrom")?.value || "";
  const boarding = routeSequence.find((stop) => String(stop.stop_id) === boardingId);
  const destinations = uniqueBy(
    boarding ? routeSequence.filter((stop) => Number(stop.stop_order) > Number(boarding.stop_order)) : [],
    "stop_id",
    "stop_name",
  );
  return `
    ${pageHead("Fare lookup", "Know the fare before you ride.", "Choose a route, then select a boarding stop and a later destination on that same route.")}
    <div class="lookup-layout">
      <section class="panel">
        <h2>Calculate your journey fare</h2>
        <form id="lookupForm" class="form-grid">
          <label class="field span-2">Route
            <select id="lookupRoute" name="route_id" required>${selectOptions(state.routes, "route_id", "route_name", "Choose a route")}</select>
          </label>
          <label class="field">Boarding stop
            <select id="lookupFrom" name="from_stop_id" required>${selectOptions(origins, "id", "name", "Choose a route first")}</select>
          </label>
          <label class="field">Destination stop
            <select id="lookupTo" name="to_stop_id" required>${selectOptions(destinations, "id", "name", "Choose boarding stop first")}</select>
          </label>
          <label class="field span-2">Journey date
            <input name="journey_date" type="date" value="${localDate()}" required>
          </label>
          <div class="form-actions"><button class="button" type="submit">Calculate fare</button></div>
          <p class="form-hint span-2">Only stops on the selected route are shown. Destination choices are restricted to stops after your boarding point.</p>
        </form>
      </section>
      <section class="panel lookup-result" id="lookupResult" aria-live="polite">
        <p class="eyebrow eyebrow-dark">Your fare</p><h2>Ready when you are</h2>
        <p class="muted">Choose a route and stop pair to look up the active approved fare stored in MySQL.</p>
      </section>
    </div>
    <section class="panel" style="margin-top:18px">
      <h2>Fare by route</h2>
      <p class="muted">Full-route reference fares. Use the calculator above for fares between intermediate stops.</p>
      ${fareTable(state.fares)}
    </section>`;
}

function uniqueBy(items, idKey, nameKey) {
  const seen = new Set();
  return items.reduce((output, item) => {
    const id = item[idKey];
    if (!seen.has(String(id))) {
      seen.add(String(id));
      output.push({ id, name: item[nameKey] });
    }
    return output;
  }, []);
}

function refreshJourneyStops(prefix, preserveFrom = "", preserveTo = "") {
  const routeId = $(`#${prefix}Route`)?.value || "";
  const routeSequence = state.routeStops
    .filter((stop) => String(stop.route_id) === routeId)
    .sort((a, b) => Number(a.stop_order) - Number(b.stop_order));
  const origins = uniqueBy(routeSequence, "stop_id", "stop_name");
  const from = $(`#${prefix}From`);
  const to = $(`#${prefix}To`);
  if (!from || !to) return;
  from.innerHTML = selectOptions(origins, "id", "name", "Choose a boarding stop");
  if (origins.some((stop) => String(stop.id) === String(preserveFrom))) from.value = String(preserveFrom);
  const boarding = routeSequence.find((stop) => String(stop.stop_id) === from.value);
  const destinations = uniqueBy(
    boarding ? routeSequence.filter((stop) => Number(stop.stop_order) > Number(boarding.stop_order)) : [],
    "stop_id", "stop_name",
  );
  to.innerHTML = selectOptions(destinations, "id", "name", "Choose a later destination");
  if (destinations.some((stop) => String(stop.id) === String(preserveTo))) to.value = String(preserveTo);
}

function fareTable(items) {
  if (!items.length) return `<div class="empty-state">No route fares are available yet.</div>`;
  const rows = [...items].sort((a, b) => a.route_name.localeCompare(b.route_name));
  return `<div class="table-wrap"><table><thead><tr><th>Route</th><th>From</th><th>To</th><th>Fare (BDT)</th></tr></thead><tbody>
    ${rows.map((fare) => `<tr><td>${escapeHtml(fare.route_name)}</td><td>${escapeHtml(fare.boarding_stop)}</td><td>${escapeHtml(fare.destination_stop)}</td><td><strong>${money(fare.approved_fare)}</strong></td></tr>`).join("")}
    </tbody></table></div>`;
}

function passwordFieldMarkup({ id, name, label, autocomplete, minLength = 1, requireComplexity = false, describedBy = "" }) {
  const complexityAttributes = requireComplexity
    ? `pattern="(?=.*[A-Z])(?=.*[a-z])(?=.*[0-9])(?=.*[^A-Za-z0-9]).{8,64}" title="Use 8–64 characters with an uppercase letter, a lowercase letter, a number, and a special character." aria-describedby="${describedBy}"`
    : "";
  return `
    <div class="field span-2">
      <label for="${id}">${label} <span class="required-indicator">Required</span></label>
      <div class="password-input-wrap">
        <input id="${id}" name="${name}" type="password" minlength="${minLength}" maxlength="64" autocomplete="${autocomplete}" ${complexityAttributes} required>
        <button class="password-toggle" type="button" data-action="toggle-password" data-target="${id}" aria-controls="${id}" aria-label="Show password" aria-pressed="false" title="Show password">
          <svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/></svg>
          <span class="password-toggle-label">Show</span>
        </button>
      </div>
    </div>`;
}

function authPage() {
  const registering = state.authMode === "register";
  const passwordGuidance = registering
    ? '<p id="passwordGuidance" class="password-guidance span-2">Use <strong>8–64 characters</strong> and include at least one uppercase letter, one lowercase letter, one number, and one special character (such as !, @, or #).</p>'
    : "";
  return `
    <section class="panel auth-card">
      <p class="eyebrow eyebrow-dark">${registering ? "New passenger account" : "Welcome back"}</p>
      <h1 class="page-title">${registering ? "Create your account" : "Sign in to Fareline"}</h1>
      <p class="muted">${registering ? "Passenger accounts can file disputes and manage their own cases." : "Sign in to file a dispute, review your cases, or open the Admin Desk."}</p>
      <form class="form-grid" data-form="auth" data-mode="${registering ? "register" : "login"}">
        ${registering ? `<label class="field span-2">Full name <span class="required-indicator">Required</span><input name="full_name" maxlength="100" autocomplete="name" required></label>` : ""}
        <label class="field span-2">Email address <span class="required-indicator">Required</span><input name="email" type="email" maxlength="100" autocomplete="email" required></label>
        ${registering ? `<label class="field span-2">Bangladesh mobile number <span class="required-indicator">Required</span><input name="phone" type="tel" inputmode="numeric" maxlength="11" minlength="11" pattern="01[3-9][0-9]{8}" autocomplete="tel-national" placeholder="e.g. 01712345678" aria-required="true" required><span class="form-hint">Enter exactly 11 digits starting with 013–019. Example: 01712345678.</span></label>` : ""}
        ${passwordGuidance}
        ${passwordFieldMarkup({ id: "authPassword", name: "password", label: "Password", autocomplete: registering ? "new-password" : "current-password", minLength: registering ? 8 : 1, requireComplexity: registering, describedBy: registering ? "passwordGuidance" : "" })}
        ${registering ? passwordFieldMarkup({ id: "authConfirmPassword", name: "confirm_password", label: "Confirm password", autocomplete: "new-password", minLength: 8, maxLength: 64 }) : ""}
        <div class="form-actions auth-actions">
          <button class="button" type="submit">${registering ? "Create new account" : "Sign in"}</button>
          <button class="button button-light" type="button" data-action="auth-mode" data-mode="${registering ? "login" : "register"}">${registering ? "Back to sign in" : "Create new account"}</button>
        </div>
      </form>
      ${!registering ? '<p class="form-hint">Administrator? Sign in here with your provisioned Admin account. The Admin Desk appears after login.</p>' : ""}
    </section>`;
}

function fileComplaintPage() {
  if (!state.user) {
    return `${pageHead("Passenger services", "File a fare dispute.", "Sign in or create a passenger account to submit and track a case.")}${authPage()}`;
  }
  if (state.user.role !== "Passenger") {
    return `${pageHead("Passenger services", "Dispute filing is for passengers.", "Sign in with a passenger account to file a new case.")}`;
  }
  const routeId = $("#complaintRoute")?.value || "";
  const routeSequence = state.routeStops
    .filter((stop) => String(stop.route_id) === routeId)
    .sort((a, b) => Number(a.stop_order) - Number(b.stop_order));
  const origins = uniqueBy(routeSequence, "stop_id", "stop_name");
  const boardingId = $("#complaintFrom")?.value || "";
  const boarding = routeSequence.find((stop) => String(stop.stop_id) === boardingId);
  const destinations = uniqueBy(
    boarding ? routeSequence.filter((stop) => Number(stop.stop_order) > Number(boarding.stop_order)) : [],
    "stop_id", "stop_name",
  );
  const busOptions = state.buses.map((bus) =>
    `<option value="${escapeHtml(bus.bus_id)}">${escapeHtml(busLabel(bus))}</option>`
  ).join("");
  return `
    ${pageHead("Passenger services", "Tell us what happened.", "Choose the route and stops, then provide your bus and payment details. A tracking number is generated when your complaint is saved.")}
    <section class="panel">
      <form id="complaintForm" class="form-grid">
        <label class="field span-2">Route
          <select id="complaintRoute" name="route_id" required>${selectOptions(state.routes, "route_id", "route_name", "Choose a route")}</select>
        </label>
        <label class="field">Boarding stop
          <select id="complaintFrom" name="from_stop_id" required>${selectOptions(origins, "id", "name", "Choose a route first")}</select>
        </label>
        <label class="field">Destination stop
          <select id="complaintTo" name="to_stop_id" required>${selectOptions(destinations, "id", "name", "Choose boarding stop first")}</select>
        </label>
        <p id="complaintFarePreview" class="form-hint span-2" aria-live="polite" aria-atomic="true">The approved fare for this route and stop pair is added automatically.</p>
        <label class="field">Bus
          <select name="bus_id" required><option value="">Choose the bus you travelled on</option>${busOptions}</select>
          <span class="form-hint">Select the actual vehicle, not just the bus operator.</span>
        </label>
        <label class="field">Journey date<input name="journey_date" type="date" value="${localDate()}" max="${localDate()}" required></label>
        <label class="field">Approximate time<input name="journey_time" type="time"></label>
        <label class="field">Amount paid (BDT)<input name="amount_paid" type="number" min="0.01" step="0.01" placeholder="e.g. 60.00" required></label>
        <label class="field span-2">What happened?<textarea name="description" maxlength="2000" placeholder="Describe the fare you were asked to pay." required></textarea></label>
        <label class="field span-2">Ticket or journey photo
          <input name="photo" type="file" accept="image/jpeg,image/png,image/webp" aria-describedby="complaintPhotoHint">
          <span id="complaintPhotoHint" class="form-hint">JPEG, PNG, or WebP; 5 MB or smaller</span>
        </label>
        <div class="form-actions"><button class="button" type="submit">Submit complaint</button><span class="form-hint">The fare record for your selected journey is attached automatically.</span></div>
      </form>
    </section>`;
}

function complaintTable(items, admin = false) {
  if (!items.length) return `<div class="empty-state">No complaints to show yet.</div>`;
  return `<div class="table-wrap"><table><thead><tr>
    <th>Tracking number</th>${admin ? "<th>Passenger</th>" : ""}
    <th>Route</th><th>Bus</th><th>Paid / fare</th><th>Difference</th><th>Status</th><th>Actions</th>
    </tr></thead><tbody>${items.map((item) => `<tr>
      <td><span class="tracking">${escapeHtml(item.tracking_number)}</span></td>
      ${admin ? `<td>${escapeHtml(item.passenger_name)}</td>` : ""}
      <td>${escapeHtml(item.route_name)}<div class="form-hint">${escapeHtml(item.boarding_stop)} → ${escapeHtml(item.destination_stop)}</div></td>
      <td>${escapeHtml(busLabel(item))}</td>
      <td>${money(item.amount_paid)}<div class="form-hint">fare ${money(item.approved_fare)}</div></td>
      <td>${money(item.fare_difference)}</td>
      <td>${statusBadge(item.status)}</td>
      <td><div class="row-actions">
        ${admin ? `
          <button class="button button-quiet" data-action="review" data-id="${item.complaint_id}" aria-label="Review complaint ${escapeHtml(item.tracking_number)}">Review</button>
          <button class="button button-quiet" data-action="view-complaint" data-id="${item.complaint_id}" aria-label="View complaint ${escapeHtml(item.tracking_number)}">View</button>
        ` : `
          ${item.photos?.length ? `<button class="button button-quiet" data-action="show-photos" data-id="${item.complaint_id}" data-count="${item.photos.length}">Evidence (${item.photos.length})</button>` : ""}
          <button class="button button-quiet" data-action="edit-complaint" data-id="${item.complaint_id}" aria-label="Edit complaint ${escapeHtml(item.tracking_number)}">Edit</button>
          <button class="button button-quiet" data-action="delete-complaint" data-id="${item.complaint_id}" aria-label="Delete complaint ${escapeHtml(item.tracking_number)}">Delete</button>
        `}
      </div></td>
    </tr>`).join("")}</tbody></table></div>`;
}
function statusBadge(status) {
  const css = status === "Resolved" ? "status-resolved" :
    status === "Rejected" ? "status-rejected" :
      status === "Under Review" ? "status-review" : "";
  return `<span class="status ${css}">${escapeHtml(status)}</span>`;
}

async function casesPage() {
  const data = await request("complaints");
  const cases = data.items;
  const pending = cases.filter((item) => item.status === "Pending").length;
  const reviewing = cases.filter((item) => item.status === "Under Review").length;
  const resolved = cases.filter((item) => ["Resolved", "Rejected"].includes(item.status)).length;
  const admin = state.user?.role === "Admin";
  return `
    ${pageHead(admin ? "Administrator workspace" : "Passenger account", admin ? "My cases" : "My complaints", admin ? "Review passenger disputes and record decisions directly from your case list." : "Your case details and the latest administrator decisions.")}
    <div class="stats-grid">
      ${statCard("Total cases", cases.length)}
      ${statCard("Pending", pending)}
      ${statCard("Under review", reviewing)}
      ${statCard("Resolved / rejected", resolved)}
    </div>
    <section class="panel"><div class="toolbar"><h2>${admin ? "All complaint cases" : "Complaint records"}</h2>${admin ? '<span class="form-hint">Use Review on a case to record a decision and remarks.</span>' : '<button class="button" data-page="file">File a dispute</button>'}</div>${complaintTable(cases, admin)}</section>`;
}

function statCard(label, value) {
  return `<div class="stat-card"><span><i class="stat-dot"></i>${escapeHtml(label)}</span><strong>${Number(value)}</strong></div>`;
}

function trackingPage() {
  return `
    ${pageHead("Case tracking", "A clear update, whenever you need one.", "Enter the tracking number and passenger email used when the complaint was filed.")}
    <div class="lookup-layout">
      <section class="panel"><h2>Find a complaint</h2>
        <form id="trackForm" class="form-grid">
          <label class="field span-2">Tracking number<input name="tracking_number" placeholder="FD-YYMMDD-XXXXXX" maxlength="20" required></label>
          <label class="field span-2">Passenger email<input name="email" type="email" maxlength="100" required></label>
          <div class="form-actions"><button class="button" type="submit">Check status</button></div>
        </form>
      </section>
      <section class="panel" id="trackResult" aria-live="polite"><p class="eyebrow eyebrow-dark">Your case</p><h2>Updates at a glance</h2><p class="muted">Case details are shown only when the tracking number and filing email match.</p></section>
    </div>`;
}

async function adminOverview() {
  const [complaintData, routes, operators] = await Promise.all([
    request("complaints"),
    request("manage/routes"),
    request("manage/operators"),
  ]);
  const complaints = complaintData.items;
  const open = complaints.filter((item) => ["Pending", "Under Review"].includes(item.status)).length;
  return `
    ${pageHead("Admin workspace", "The admin desk.", "Review complaints, keep fare records current, and understand where disputes are happening.")}
    <div class="stats-grid">
      ${statCard("Total complaints", complaints.length)}
      ${statCard("Open cases", open)}
      ${statCard("Routes", routes.items.length)}
      ${statCard("Operators", operators.items.length)}
    </div>
    <section class="panel"><div class="toolbar"><h2>Complaint records</h2><button class="button button-light" data-action="open-review">Record a review</button></div>${complaintTable(complaints, true)}</section>
    <div class="two-column" style="margin-top:16px">
      <section class="panel"><h2>Disputed routes</h2><div class="report-list" id="routeReport">Loading report…</div></section>
      <section class="panel"><h2>Operator complaints</h2><div class="report-list" id="operatorReport">Loading report…</div></section>
    </div>`;
}

async function loadReports() {
  try {
    const [routes, operators] = await Promise.all([
      request("manage/route-reports"),
      request("manage/operator-reports"),
    ]);
    $("#routeReport").innerHTML = routes.items.length ? routes.items.map((row) =>
      `<p>${escapeHtml(row.route_name)} · ${Number(row.total_complaints)} complaints · avg ${money(row.avg_overcharge)}</p>`
    ).join("") : `<p class="muted">No route disputes recorded yet.</p>`;
    $("#operatorReport").innerHTML = operators.items.length ? operators.items.map((row) =>
      `<p>${escapeHtml(row.operator_name)} · ${Number(row.total_complaints)} complaints · total ${money(row.total_overcharge)}</p>`
    ).join("") : `<p class="muted">No operator complaints recorded yet.</p>`;
  } catch (error) {
    announce(error.message, true);
  }
}

async function renderAdmin() {
  const requestedPage = state.page;
  const requestedTab = state.adminTab;
  const requestedResource = state.manageResource;
  const tabs = [
    ["overview", "Overview"],
    ["manage", "Manage data"],
    ["reviews", "Review history"],
  ];
  let content = "";
  if (requestedTab === "overview") content = await adminOverview();
  if (requestedTab === "manage") content = await managePage();
  if (requestedTab === "reviews") content = await reviewsPage();

  // A slower request from an earlier tab must never overwrite the screen the
  // administrator selected while that request was still in flight.
  if (state.page !== requestedPage || state.adminTab !== requestedTab ||
      (requestedTab === "manage" && state.manageResource !== requestedResource)) {
    return;
  }

  const tabNavigation = `<div class="admin-tabs" role="group" aria-label="Admin desk sections" style="margin:0 0 16px">${tabs.map(([key, label]) =>
    `<button class="admin-tab ${requestedTab === key ? "active" : ""}" type="button" aria-pressed="${requestedTab === key}" data-action="admin-tab" data-tab="${key}">${label}</button>`
  ).join("")}</div>`;
  const headingEnd = content.indexOf("</div>");
  app.innerHTML = headingEnd === -1
    ? `${tabNavigation}${content}`
    : `${content.slice(0, headingEnd + 6)}${tabNavigation}${content.slice(headingEnd + 6)}`;
  if (requestedTab === "overview") loadReports();
}

async function managePage() {
  const config = resourceConfig[state.manageResource];
  if (state.manageResource === "route-stops") await loadStops();
  if (state.user?.role === "Admin" && ["fares", "route-stops"].includes(state.manageResource)) {
    state.adminRoutes = (await request("manage/routes")).items;
  }
  if (state.manageResource === "buses") {
    const lookup = await request("manage/operators");
    state.operators = lookup.items;
  }
  const result = await request(`manage/${state.manageResource}`);
  const rows = result.items;
  return `
    ${pageHead("Administrator tools", "Manage the fare network.", "Create, update, and remove transport records. Existing complaint history remains protected by database relationships.")}
    <div class="admin-tabs" role="group" aria-label="Manage data type">${Object.entries(resourceConfig).map(([key, resource]) =>
      `<button class="admin-tab ${state.manageResource === key ? "active" : ""}" type="button" aria-pressed="${state.manageResource === key}" data-action="manage-tab" data-resource="${key}">${resource.label}</button>`
    ).join("")}</div>
    <div class="two-column">
      <section class="panel"><h2 id="manageFormTitle">Add ${config.singular}</h2>
        ${config.description ? `<p class="form-hint management-guidance">${escapeHtml(config.description)}</p>` : ""}
        <form id="manageForm" class="form-grid" data-resource="${state.manageResource}">
          <input type="hidden" name="record_id">
          ${config.fields.map((field) => renderField(field)).join("")}
          <div class="form-actions"><button class="button" type="submit" id="manageSubmit">Create ${config.singular}</button><button class="button button-light" type="button" data-action="reset-manage" hidden>Cancel edit</button></div>
        </form>
      </section>
      <section class="panel"><h2>${config.label}</h2>
        <label class="field" style="margin-bottom:13px">Search records<input class="search-input" id="manageSearch" placeholder="Filter this list"></label>
        ${manageTable(config, rows)}
      </section>
    </div>`;
}

function renderField(field, value = "") {
  const options = field.type === "select"
    ? field.options.map((option) => `<option value="${escapeHtml(option)}" ${String(value) === option ? "selected" : ""}>${escapeHtml(option)}</option>`).join("")
    : field.type === "lookup"
      ? ((field.lookup === "routes" && state.user?.role === "Admin" ? state.adminRoutes : state[field.lookup]) || []).map((option) =>
        `<option value="${escapeHtml(option[field.valueKey])}" ${String(value) === String(option[field.valueKey]) ? "selected" : ""}>${escapeHtml(option[field.textKey])}</option>`
      ).join("")
      : "";
  const type = field.type === "lookup" || field.type === "route-stop" ? "select" : (field.type || "text");
  const attributes = [
    field.type === "number" ? `min="${field.min}" step="${field.step}"` : "",
    field.maxLength ? `maxlength="${field.maxLength}"` : "",
  ].filter(Boolean).join(" ");
  return `<label class="field">${escapeHtml(field.label)}
    ${type === "select"
      ? `<select name="${field.key}" ${field.required ? "required" : ""}><option value="">Choose ${escapeHtml(field.label.toLowerCase())}</option>${options}</select>`
      : `<input name="${field.key}" type="${type}" value="${escapeHtml(value)}" ${attributes} ${field.required ? "required" : ""}>`}
  </label>`;
}

function refreshManageFareStops(fromStopId = "", toStopId = "") {
  const form = $("#manageForm");
  if (!form || state.manageResource !== "fares") return;
  const routeId = form.elements.route_id?.value || "";
  const sequence = state.routeStops
    .filter((stop) => String(stop.route_id) === String(routeId))
    .sort((a, b) => Number(a.stop_order) - Number(b.stop_order));
  const fromSelect = form.elements.from_stop_id;
  const toSelect = form.elements.to_stop_id;
  if (!fromSelect || !toSelect) return;
  const boardingOptions = uniqueBy(sequence, "stop_id", "stop_name");
  fromSelect.innerHTML = selectOptions(boardingOptions, "id", "name", "Choose a boarding stop");
  if (boardingOptions.some((stop) => String(stop.id) === String(fromStopId))) fromSelect.value = String(fromStopId);
  const boarding = sequence.find((stop) => String(stop.stop_id) === String(fromSelect.value));
  const destinationOptions = uniqueBy(
    boarding ? sequence.filter((stop) => Number(stop.stop_order) > Number(boarding.stop_order)) : [],
    "stop_id",
    "stop_name",
  );
  toSelect.innerHTML = selectOptions(destinationOptions, "id", "name", "Choose a later destination");
  if (destinationOptions.some((stop) => String(stop.id) === String(toStopId))) toSelect.value = String(toStopId);
}

function manageTable(config, rows) {
  if (!rows.length) return `<div class="empty-state">No ${escapeHtml(config.label.toLowerCase())} have been added.</div>`;
  const columnLabels = {
    operator_name: "Operator", contact_phone: "Contact phone", status: "Status", bus_count: "Buses",
    route_name: "Route", origin: "Origin", destination: "Destination", stop_count: "Stops",
    active_fare_count: "Active fares", required_fare_count: "Required fares", missing_pair_count: "Missing fares",
    readiness: "Setup status", stop_name: "Stop", area: "Area", route_count: "Routes",
    bus_number: "Registration number", license_no: "Operator licence", bus_type: "Bus type", boarding_stop: "Boarding stop",
    destination_stop: "Destination stop", approved_fare: "Fare (BDT)", effective_from: "Effective from",
    effective_to: "Effective to", stop_order: "Sequence number",
  };
  const headers = config.columns.map((column) => "<th>" + escapeHtml(columnLabels[column] || column.replaceAll("_", " ")) + "</th>").join("");
  const rowId = (row) => config === resourceConfig["route-stops"] ? `${row.route_id}-${row.stop_id}` : "";
  const idField = { operators: "operator_id", routes: "route_id", stops: "stop_id", buses: "bus_id", fares: "fare_id", "route-stops": null }[state.manageResource];
  return `<div class="table-wrap"><table><thead><tr>${headers}<th>Actions</th></tr></thead><tbody>
    ${rows.map((row) => {
      const rowLabel = String(row.operator_name || row.route_name || row.stop_name || row.bus_number || row.boarding_stop || row.stop_order || config.singular);
      return `<tr data-searchable="${escapeHtml(config.columns.map((key) => row[key] ?? "").join(" "))}">
      ${config.columns.map((key) => {
        if (key === "readiness") {
          const readiness = row.readiness || "Draft";
          const badgeClass = readiness === "Ready" ? "status-resolved" : "status-review";
          return `<td><span class="status ${badgeClass}">${escapeHtml(readiness)}</span></td>`;
        }
        const value = key === "approved_fare" ? money(row[key]) : ["bus_number", "license_no"].includes(key) ? (displayIdentifier(row[key]) || "—") : (row[key] ?? "—");
        return `<td>${escapeHtml(value)}</td>`;
      }).join("")}
      <td><div class="row-actions"><button class="button button-quiet" type="button" aria-label="Edit ${escapeHtml(config.singular)}: ${escapeHtml(rowLabel)}" data-action="edit-resource" data-resource="${state.manageResource}" data-id="${idField ? row[idField] : rowId(row)}">Edit</button>
      <button class="button button-quiet" type="button" aria-label="Delete ${escapeHtml(config.singular)}: ${escapeHtml(rowLabel)}" data-action="delete-resource" data-resource="${state.manageResource}" data-id="${idField ? row[idField] : row.route_id}" ${state.manageResource === "route-stops" ? `data-stop-id="${row.stop_id}"` : ""}>Delete</button></div></td>
    </tr>`;
    }).join("")}</tbody></table></div>`;
}

async function reviewsPage() {
  const result = await request("reviews");
  const items = result.items;
  return `
    ${pageHead("Administrator tools", "A complete decision history.", "Review records are append-only so the full complaint audit trail is preserved.")}
    <section class="panel"><div class="toolbar"><h2>Recorded decisions</h2><button class="button" data-action="open-review">Record a review</button></div>
      ${items.length ? `<div class="table-wrap"><table><thead><tr><th>Tracking number</th><th>Decision</th><th>Admin</th><th>Remarks</th><th>Time</th></tr></thead><tbody>
      ${items.map((item) => `<tr><td class="tracking">${escapeHtml(item.tracking_number)}</td><td>${statusBadge(item.decision)}</td><td>${escapeHtml(item.admin_name)}</td><td>${escapeHtml(item.remarks || "—")}</td><td>${escapeHtml(item.reviewed_at)}</td></tr>`).join("")}
      </tbody></table></div>` : `<div class="empty-state">No reviews have been recorded.</div>`}
    </section>`;
}

async function render() {
  if (state.page === "home") app.innerHTML = homePage();
  else if (state.page === "fares") {
    if (!lookupPromises.fares) {
      app.innerHTML = '<section class="panel"><p class="muted">Loading active fare records…</p></section>';
      try { await loadFares(); }
      catch (error) { showErrorPage(error); return; }
      if (state.page !== "fares") return;
    }
    app.innerHTML = fareLookupPage();
  } else if (state.page === "file") {
    if (state.user?.role === "Passenger" && !lookupPromises.buses) {
      app.innerHTML = '<section class="panel"><p class="muted">Loading available buses…</p></section>';
      try { await loadBuses(); }
      catch (error) { showErrorPage(error); return; }
      if (state.page !== "file") return;
    }
    app.innerHTML = fileComplaintPage();
  } else if (state.page === "track") app.innerHTML = trackingPage();
  else if (state.page === "auth") app.innerHTML = authPage();
  else if (state.page === "cases") {
    if (!state.user) { setPage("auth"); return; }
    try {
      if (state.user.role === "Passenger" && !lookupPromises.buses) await loadBuses();
      if (state.page !== "cases") return;
      app.innerHTML = await casesPage();
    } catch (error) { showErrorPage(error); }
  } else if (state.page === "admin") {
    if (state.user?.role !== "Admin") { setPage("home"); announce("Administrator access is required.", true); return; }
    try { await renderAdmin(); }
    catch (error) { showErrorPage(error); }
  }
  updateNavigationState();
  decorateFormFields(app);
  decorateTableHeaders(app);
  app.focus({ preventScroll: true });
}

function decorateTableHeaders(root) {
  root.querySelectorAll("table thead th").forEach((header) => {
    if (!header.hasAttribute("scope")) header.setAttribute("scope", "col");
  });
  root.querySelectorAll("table tbody th").forEach((header) => {
    if (!header.hasAttribute("scope")) header.setAttribute("scope", "row");
  });
}

function decorateFormFields(root) {
  root.querySelectorAll("form label.field").forEach((label) => {
    const control = label.querySelector("input:not([type=hidden]), select, textarea");
    if (!control) return;
    if (control.required) {
      if (!label.querySelector(".required-indicator")) {
        const marker = document.createElement("span");
        marker.className = "required-indicator";
        marker.textContent = "Required";
        control.insertAdjacentElement("beforebegin", marker);
      }
      return;
    }
    if (/\boptional\b/i.test(label.textContent) || label.querySelector(".optional-indicator")) return;
    const marker = document.createElement("span");
    marker.className = "optional-indicator";
    marker.textContent = "Optional";
    control.insertAdjacentElement("beforebegin", marker);
  });
}



function showErrorPage(error) {
  app.innerHTML = `<section class="panel"><p class="eyebrow eyebrow-dark">Unable to load</p><h1 class="page-title">The database could not be reached.</h1><p class="muted">${escapeHtml(error.message)}</p><button class="button" data-action="retry">Try again</button></section>`;
}

function dialog(title, content) {
  let element = $("#appDialog");
  if (!element) {
    document.body.insertAdjacentHTML("beforeend", `<dialog id="appDialog"><div class="dialog-head"><h2></h2><button class="icon-button" data-action="close-dialog" aria-label="Close dialog">×</button></div><div class="dialog-body"></div></dialog>`);
    element = $("#appDialog");
  }
  $(".dialog-head h2", element).textContent = title;
  $(".dialog-body", element).innerHTML = content;
  decorateFormFields(element);
  decorateTableHeaders(element);
  element.showModal();
  return element;
}

async function openComplaintEditor(id) {
  const { item } = await request(`complaints/${id}`);
  const routeResponse = await request(`fares?route_id=${encodeURIComponent(item.route_id)}`);
  const routeFares = routeResponse.items;
  if (!routeFares.some((fare) => Number(fare.fare_id) === Number(item.fare_id)) && item.fare_id) {
    routeFares.unshift({
      fare_id: item.fare_id, boarding_stop: item.boarding_stop,
      destination_stop: item.destination_stop, approved_fare: item.approved_fare,
    });
  }
  const fareOptions = routeFares.map((fare) =>
    `<option value="${fare.fare_id}" ${Number(fare.fare_id) === Number(item.fare_id) ? "selected" : ""}>${escapeHtml(`${fare.boarding_stop} to ${fare.destination_stop} - ${money(fare.approved_fare)}`)}</option>`
  ).join("");
  const busOptions = state.buses.map((bus) =>
    `<option value="${bus.bus_id}" ${Number(bus.bus_id) === Number(item.bus_id) ? "selected" : ""}>${escapeHtml(busLabel(bus))}</option>`
  ).join("");
  dialog(`Edit ${item.tracking_number}`, `
    <form id="editComplaintForm" class="form-grid" data-id="${item.complaint_id}">
      <label class="field span-2">Fare<select name="fare_id" required>${fareOptions}</select></label>
      <label class="field">Bus<select name="bus_id" required>${busOptions}</select></label>
      <label class="field">Journey date<input type="date" name="journey_date" value="${escapeHtml(item.journey_date)}" required></label>
      <label class="field">Journey time<input type="time" name="journey_time" value="${escapeHtml((item.journey_time || "").slice(0, 5))}"></label>
      <label class="field">Amount paid<input type="number" name="amount_paid" min="0.01" step="0.01" value="${escapeHtml(item.amount_paid)}" required></label>
      <label class="field span-2">Description<textarea name="description" maxlength="2000">${escapeHtml(item.description || "")}</textarea></label>
      <div class="form-actions"><button class="button" type="submit">Save changes</button></div>
    </form>`);
}


async function openComplaintViewer(id) {
  const { item } = await request(`complaints/${id}`);
  const journeyTime = item.journey_time ? String(item.journey_time).slice(0, 5) : "Not recorded";
  const bus = [displayIdentifier(item.bus_number), item.bus_type].filter(Boolean).join(" - ") || String(item.bus_id);
  const details = [
    ["Tracking number", item.tracking_number],
    ["Passenger", `${item.passenger_name} (${item.passenger_email})`],
    ["Route", item.route_name],
    ["Boarding stop", item.boarding_stop],
    ["Destination", item.destination_stop],
    ["Bus", bus],
    ["Journey date", item.journey_date],
    ["Journey time", journeyTime],
    ["Amount paid", money(item.amount_paid)],
    ["Approved fare", money(item.approved_fare)],
    ["Difference", money(item.fare_difference)],
    ["Status", item.status],
    ["Filed at", item.filed_at],
    ["Passenger's description", item.description || "No description supplied"],
  ];
  const rows = details.map(([label, value]) =>
    `<tr><th scope="row">${escapeHtml(label)}</th><td>${escapeHtml(value)}</td></tr>`
  ).join("");
  const photos = item.photos || [];
  const evidence = photos.length
    ? `<div class="evidence-list">${photos.map((photo, index) =>
        `<a class="evidence-link" href="api.php?path=photos%2F${photo.photo_id}" target="_blank" rel="noopener">View evidence image ${index + 1}</a>`
      ).join("")}</div>`
    : `<p class="muted">No evidence photos are attached to this complaint.</p>`;
  dialog("View complaint " + item.tracking_number, `
    <p class="muted">Original passenger-submitted details. This view is read-only.</p>
    <div class="table-wrap"><table><tbody>${rows}</tbody></table></div>
    <section class="panel" style="margin-top:14px"><h3>Evidence photos</h3>${evidence}</section>
  `);
}

async function openReviewForm(selectedComplaintId = "") {
  const result = await request("complaints");
  const cases = result.items;
  dialog("Record an administrator review", `
    <form id="reviewForm" class="form-grid">
      <label class="field span-2">Complaint
        <select name="complaint_id" required><option value="">Choose a complaint</option>${cases.map((item) =>
          `<option value="${item.complaint_id}" ${String(item.complaint_id) === String(selectedComplaintId) ? "selected" : ""}>${escapeHtml(`${item.tracking_number} · ${item.passenger_name} · ${item.status}`)}</option>`
        ).join("")}</select>
      </label>
      <label class="field span-2">Decision
        <select name="decision" required><option>Under Review</option><option>Resolved</option><option>Rejected</option></select>
      </label>
      <label class="field span-2">Remarks<textarea name="remarks" maxlength="2000" placeholder="Add the reason or next steps"></textarea></label>
      <div class="form-actions"><button class="button" type="submit">Save review</button></div>
    </form>`);
}

function reportStatus(item) {
  const steps = ["Pending", "Under Review", "Resolved"];
  const index = item.status === "Rejected" ? 2 : steps.indexOf(item.status);
  return `<div class="case-result"><span class="tracking">${escapeHtml(item.tracking_number)}</span><h3>${escapeHtml(item.status)}</h3>
    ${steps.map((step, position) => `<div class="status-step"><span class="step-dot ${position < index ? "past" : position === index ? "current" : ""}"></span>${step === "Resolved" && item.status === "Rejected" ? "Resolved / rejected" : step}</div>`).join("")}
    <p class="muted" style="margin-top:15px">${escapeHtml(item.route_name)} · ${escapeHtml(item.boarding_stop)} to ${escapeHtml(item.destination_stop)} · filed ${escapeHtml(item.filed_at)}</p></div>`;
}

function formObject(form) {
  return Object.fromEntries(new FormData(form).entries());
}

document.addEventListener("click", async (event) => {
  const pageButton = event.target.closest("[data-page]");
  if (pageButton) {
    event.preventDefault();
    setPage(pageButton.dataset.page);
    return;
  }
  const button = event.target.closest("[data-action]");
  if (!button) return;
  const action = button.dataset.action;
  try {
    if (action === "auth-mode") {
      state.authMode = button.dataset.mode;
      setPage("auth");
    } else if (action === "toggle-password") {
      const passwordInput = document.getElementById(button.dataset.target);
      if (passwordInput) {
        const isHidden = passwordInput.type === "password";
        passwordInput.type = isHidden ? "text" : "password";
        button.setAttribute("aria-label", isHidden ? "Hide password" : "Show password");
        button.setAttribute("title", isHidden ? "Hide password" : "Show password");
        button.setAttribute("aria-pressed", String(isHidden));
        const toggleLabel = $(".password-toggle-label", button);
        if (toggleLabel) toggleLabel.textContent = isHidden ? "Hide" : "Show";
        button.innerHTML = (isHidden
          ? '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M3 3l18 18M10.6 10.6a2 2 0 0 0 2.8 2.8M9.9 5.2A10.8 10.8 0 0 1 12 5c6.4 0 10 7 10 7a17 17 0 0 1-3.1 3.8M6.2 6.2C3.5 8.1 2 12 2 12s3.6 7 10 7c1 0 1.9-.2 2.8-.5"/></svg>'
          : '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/></svg>') +
          '<span class="password-toggle-label">' + (isHidden ? "Hide" : "Show") + '</span>';
      }
    } else if (action === "admin-tab") {
      state.adminTab = button.dataset.tab;
      await render();
    } else if (action === "manage-tab") {
      state.manageResource = button.dataset.resource;
      await render();
    } else if (action === "retry") {
      if (state.page === "fares") await loadFares();
      else if ((state.page === "file" || state.page === "cases") && state.user?.role === "Passenger") await loadBuses();
      else if (state.page === "admin" && state.manageResource === "route-stops") await loadStops();
      else await loadLookups();
      await render();
    } else if (action === "view-complaint") {
      await openComplaintViewer(button.dataset.id);
    } else if (action === "edit-complaint") {
      await openComplaintEditor(button.dataset.id);
    } else if (action === "delete-complaint") {
      if (window.confirm("Delete this complaint? Its photos and review history will also be removed.")) {
        await request(`complaints/${button.dataset.id}`, { method: "DELETE" });
        announce("Complaint deleted.");
        await render();
      }
    } else if (action === "review" || action === "open-review") {
      await openReviewForm(action === "review" ? button.dataset.id : "");
    } else if (action === "edit-resource") {
      const { items } = await request(`manage/${button.dataset.resource}`);
      const row = items.find((item) => String(
        button.dataset.resource === "route-stops"
          ? `${item.route_id}-${item.stop_id}`
          : item[{ operators: "operator_id", routes: "route_id", stops: "stop_id", buses: "bus_id", fares: "fare_id" }[button.dataset.resource]]
      ) === button.dataset.id);
      if (!row) throw new Error("That record is no longer available.");
      const form = $("#manageForm");
      const config = resourceConfig[button.dataset.resource];
      form.elements.record_id.value = button.dataset.id;
      config.fields.forEach((field) => {
        const control = form.elements[field.key];
        if (control) control.value = row[field.key] ?? "";
      });
      if (button.dataset.resource === "fares") refreshManageFareStops(row.from_stop_id, row.to_stop_id);
      $("#manageFormTitle").textContent = `Edit ${config.singular}`;
      $("#manageSubmit").textContent = `Save ${config.singular}`;
      $('[data-action="reset-manage"]', app).hidden = false;
      form.scrollIntoView({ behavior: window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth", block: "center" });
    } else if (action === "reset-manage") {
      $("#manageForm").reset();
      $("#manageForm").elements.record_id.value = "";
      if (state.manageResource === "fares") refreshManageFareStops();
      $("#manageFormTitle").textContent = `Add ${resourceConfig[state.manageResource].singular}`;
      $("#manageSubmit").textContent = `Create ${resourceConfig[state.manageResource].singular}`;
      button.hidden = true;
    } else if (action === "delete-resource") {
      const name = resourceConfig[button.dataset.resource].singular;
      if (window.confirm(`Delete this ${name}? Records used by fares or complaints cannot be removed.`)) {
        const path = button.dataset.resource === "route-stops"
          ? `manage/route-stops/${button.dataset.id}?stop_id=${button.dataset.stopId}`
          : `manage/${button.dataset.resource}/${button.dataset.id}`;
        await request(path, { method: "DELETE" });
        announce(`${name[0].toUpperCase()}${name.slice(1)} deleted.`);
        await render();
      }
    } else if (action === "show-photos") {
      const result = await request(`complaints/${button.dataset.id}`);
      const photos = result.item.photos || [];
      dialog("Complaint evidence", photos.length
        ? `<div class="evidence-list">${photos.map((photo) => `<a class="evidence-link" href="api.php?path=photos%2F${photo.photo_id}" target="_blank" rel="noopener">Open evidence photo</a><button class="button button-quiet" data-action="delete-photo" data-id="${photo.photo_id}">Remove</button>`).join("")}</div>`
        : `<p class="muted">No evidence photos are attached to this complaint.</p>`);
    } else if (action === "delete-photo") {
      await request(`photos/${button.dataset.id}`, { method: "DELETE" });
      announce("Evidence photo removed.");
      $("#appDialog")?.close();
      await render();
    } else if (action === "close-dialog") {
      $("#appDialog")?.close();
    }
  } catch (error) {
    announce(error.message, true);
  }
});

function validateEvidencePhoto(photo) {
  if (!photo) return;
  if (photo.size > 5 * 1024 * 1024) {
    throw new Error("Evidence photos must be 5 MB or smaller.");
  }
  if (!["image/jpeg", "image/png", "image/webp"].includes(photo.type)) {
    throw new Error("Evidence must be a JPEG, PNG, or WebP image.");
  }
}

document.addEventListener("submit", async (event) => {
  const form = event.target;
  if (!(form instanceof HTMLFormElement)) return;
  event.preventDefault();
  const submitButton = form.querySelector('button[type="submit"]');
  if (submitButton?.disabled) return;
  const submitLabel = submitButton?.textContent || "";
  form.setAttribute("aria-busy", "true");
  if (submitButton) {
    submitButton.disabled = true;
    submitButton.textContent = "Please wait…";
  }
  try {
    if (form.id === "lookupForm") {
      const values = formObject(form);
      const result = await request(`lookup?route_id=${encodeURIComponent(values.route_id)}&from_stop_id=${encodeURIComponent(values.from_stop_id)}&to_stop_id=${encodeURIComponent(values.to_stop_id)}&journey_date=${encodeURIComponent(values.journey_date)}`);
      const panel = $("#lookupResult");
      if (result.items.length) {
        const fare = result.items[0];
        panel.innerHTML = `<p class="eyebrow eyebrow-dark">Fare chart: ${escapeHtml(fare.route_name)}</p><div class="fare-price">${money(fare.approved_fare)} <small>BDT</small></div><h2>${escapeHtml(fare.boarding_stop)} to ${escapeHtml(fare.destination_stop)}</h2><p class="muted">Stored fare for the selected boarding and destination stops.</p>`;
      } else {
        panel.innerHTML = `<p class="eyebrow eyebrow-dark">Fare unavailable</p><h2>This journey has no fare record.</h2><p class="muted">Please contact the Fareline administrator to add the missing fare record.</p>`;
      }
    } else if (form.id === "trackForm") {
      const values = formObject(form);
      const trackingNumber = values.tracking_number.trim();
      const email = values.email.trim();
      const result = await request(`track?tracking_number=${encodeURIComponent(trackingNumber)}&email=${encodeURIComponent(email)}`);
      state.trackLookup = { trackingNumber, email };
      form.dataset.dirty = "false";
      $("#trackResult").innerHTML = `<p class="eyebrow eyebrow-dark">Your case</p>${reportStatus(result.item)}`;
    } else if (form.dataset.form === "auth") {
      const mode = form.dataset.mode;
      if (mode === "register") {
        const confirmation = form.elements.confirm_password;
        confirmation.setCustomValidity(
          form.elements.password.value === confirmation.value
            ? ""
            : "The passwords do not match.",
        );
        if (!confirmation.reportValidity()) return;
      }
      const result = await request(`auth/${mode}`, { method: "POST", body: formObject(form) });
      state.user = result.user;
      state.csrfToken = result.csrfToken;
      await loadLookups();
      renderAccount();
      announce(mode === "register" ? "Passenger account created." : `Welcome back, ${result.user.full_name}.`);
      setPage(mode === "register" ? "file" : (result.user.role === "Admin" ? "admin" : "cases"));
    } else if (form.id === "complaintForm") {
      const values = formObject(form);
      const photo = form.elements.photo.files[0];
      validateEvidencePhoto(photo);
      const quote = await request(`lookup?route_id=${encodeURIComponent(values.route_id)}&from_stop_id=${encodeURIComponent(values.from_stop_id)}&to_stop_id=${encodeURIComponent(values.to_stop_id)}&journey_date=${encodeURIComponent(values.journey_date)}`);
      if (!quote.items.length) throw new Error("No fare is available for the selected journey. Please contact the Fareline administrator.");
      values.fare_id = quote.items[0].fare_id;
      delete values.route_id;
      delete values.from_stop_id;
      delete values.to_stop_id;
      delete values.photo;
      const result = await request("complaints", { method: "POST", body: values });
      if (photo) {
        const formData = new FormData();
        formData.append("photo", photo);
        try {
          await request(`complaints/${result.item.complaint_id}/photos`, { method: "POST", body: formData });
        } catch (error) {
          announce(`Complaint saved as ${result.item.tracking_number}, but its photo could not be uploaded: ${error.message}`, true);
          setPage("cases");
          return;
        }
      }
      announce(`Complaint saved. Tracking number: ${result.item.tracking_number}`);
      setPage("cases");
    } else if (form.id === "editComplaintForm") {
      await request(`complaints/${form.dataset.id}`, { method: "PUT", body: formObject(form) });
      $("#appDialog").close();
      announce("Complaint updated.");
      await render();
    } else if (form.id === "reviewForm") {
      await request("reviews", { method: "POST", body: formObject(form) });
      $("#appDialog").close();
      announce("Review saved. The complaint status has been synchronized.");
      state.adminTab = "overview";
      await render();
    } else if (form.id === "manageForm") {
      const values = formObject(form);
      const id = values.record_id;
      delete values.record_id;
      const routeStopsId = state.manageResource === "route-stops" && id ? id.split("-")[0] : "";
      const url = id
        ? `manage/${state.manageResource}/${routeStopsId || id}`
        : `manage/${state.manageResource}`;
      await request(url, { method: id ? "PUT" : "POST", body: values });
      const changedResource = state.manageResource;
      announce(`${resourceConfig[changedResource].singular} ${id ? "updated" : "created"}.`);
      await refreshLookupsAfterManage(changedResource);
      await render();
    }
  } catch (error) {
    announce(error.message, true);
  } finally {
    form.removeAttribute("aria-busy");
    if (submitButton) {
      submitButton.disabled = false;
      submitButton.textContent = submitLabel;
    }
  }
});

document.addEventListener("change", (event) => {
  const changedForm = event.target.closest("form");
  if (changedForm) changedForm.dataset.dirty = "true";
  if (changedForm?.id === "trackForm") state.trackLookup = null;

  const manageForm = event.target.closest("#manageForm");
  if (manageForm) manageForm.dataset.dirty = "true";

  if (event.target.closest("#manageForm") && event.target.name === "route_id" && state.manageResource === "fares") {
    refreshManageFareStops();
  } else if (event.target.closest("#manageForm") && event.target.name === "from_stop_id" && state.manageResource === "fares") {
    const currentTo = $("#manageForm").elements.to_stop_id.value;
    refreshManageFareStops(event.target.value, currentTo);
  }
  if (["lookupRoute", "lookupFrom"].includes(event.target.id)) {
    const oldFrom = event.target.id === "lookupFrom" ? event.target.value : "";
    refreshJourneyStops("lookup", oldFrom, $("#lookupTo")?.value || "");
  } else if (["complaintRoute", "complaintFrom"].includes(event.target.id)) {
    const oldFrom = event.target.id === "complaintFrom" ? event.target.value : "";
    refreshJourneyStops("complaint", oldFrom, $("#complaintTo")?.value || "");
  }
});

document.addEventListener("input", (event) => {
  const changedForm = event.target.closest("form");
  if (changedForm) changedForm.dataset.dirty = "true";
  if (changedForm?.id === "trackForm") state.trackLookup = null;

  const manageForm = event.target.closest("#manageForm");
  if (manageForm) manageForm.dataset.dirty = "true";

  if (event.target.id === "manageSearch") {
    const query = event.target.value.toLowerCase();
    event.target.closest(".panel").querySelectorAll("tbody tr").forEach((row) => {
      row.hidden = !row.dataset.searchable.toLowerCase().includes(query);
    });
  }

  const authForm = event.target.closest('form[data-form="auth"][data-mode="register"]');
  if (authForm) {
    const password = authForm.elements.password;
    const confirmation = authForm.elements.confirm_password;
    if (password && confirmation) {
      confirmation.setCustomValidity(
        confirmation.value && password.value !== confirmation.value
          ? "The passwords do not match."
          : "",
      );
    }
  }
});

$("#accountButton").addEventListener("click", async () => {
  if (!state.user) {
    if (isGitHubPages) {
      window.location.assign("https://fareline-production.up.railway.app/?auth=login");
      return;
    }
    state.authMode = "login";
    setPage("auth");
    return;
  }
  try {
    const result = await request("auth/logout", { method: "POST", body: {} });
    state.user = null;
    state.csrfToken = result.csrfToken;
    renderAccount();
    announce("You are signed out.");
    setPage("home");
  } catch (error) {
    announce(error.message, true);
  }
});

$("#createAccountButton").addEventListener("click", () => {
  if (state.user) return;
  if (isGitHubPages) {
    window.location.assign("https://fareline-production.up.railway.app/?auth=register");
    return;
  }
  state.authMode = "register";
  setPage("auth");
});

async function initialize() {
  try {
    const session = await request("me");
    state.user = session.user;
    state.csrfToken = session.csrfToken;
    await loadLookups();
    setConnection(true);
  } catch (error) {
    setConnection(false, isGitHubPages
      ? "GitHub Pages is a visual preview. Open live Fareline for database, passenger-account, and Admin Desk access."
      : "The database connection is unavailable. Check the PHP/MySQL service and try again.");
    console.info("Fareline API is not available on this host:", error.message);
  }
  renderAccount();
  await render();
}

let catalogueRefreshInFlight = false;

async function refreshLiveCatalogue() {
  if (isGitHubPages || !state.connection || catalogueRefreshInFlight) return;
  catalogueRefreshInFlight = true;

  try {
    const [routes, routeStops, stops, fares, buses] = await Promise.all([
      request("routes"),
      request("route-stops"),
      request("stops"),
      request("fares"),
      request("buses"),
    ]);

    state.routes = routes.items;
    state.routeStops = routeStops.items;
    state.stops = stops.items;
    state.fares = fares.items;
    state.buses = buses.items;

    lookupPromises.routeData = Promise.resolve(true);
    lookupPromises.fares = Promise.resolve(state.fares);
    lookupPromises.stops = Promise.resolve(state.stops);
    lookupPromises.buses = Promise.resolve(state.buses);

    const activeDialog = document.querySelector("dialog[open]");
    const activeForm = $("#app form");
    const formIsBeingEdited = Boolean(activeForm && (
      activeForm.dataset.dirty === "true" ||
      activeForm.contains(document.activeElement)
    ));

    if (!activeDialog) {
      if (state.page === "home" || state.page === "cases") {
        await render();
      } else if (state.page === "fares" || state.page === "file") {
        if (!formIsBeingEdited) await render();
      } else if (state.page === "track" && state.trackLookup) {
        const { trackingNumber, email } = state.trackLookup;
        const result = await request(
          `track?tracking_number=${encodeURIComponent(trackingNumber)}&email=${encodeURIComponent(email)}`
        );
        const resultPanel = $("#trackResult");
        if (resultPanel) {
          resultPanel.innerHTML = `<p class="eyebrow eyebrow-dark">Your case</p>${reportStatus(result.item)}`;
        }
      } else if (state.page === "admin") {
        if (state.adminTab === "overview" || state.adminTab === "reviews") {
          await render();
        } else if (state.adminTab === "manage") {
          const form = $("#manageForm");
          const search = $("#manageSearch");
          const editing = Boolean(form && (
            form.elements.record_id?.value ||
            form.dataset.dirty === "true" ||
            document.activeElement === search ||
            (search && search.value.trim() !== "")
          ));
          if (!editing) await render();
        }
      }
    }
  } catch (error) {
    console.warn("Fareline background database refresh failed:", error.message);
  } finally {
    catalogueRefreshInFlight = false;
  }
}

initialize().then(() => {
  if (isGitHubPages) return;
  window.setInterval(() => {
    if (!document.hidden) refreshLiveCatalogue();
  }, 30000);
  window.addEventListener("focus", refreshLiveCatalogue);
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) refreshLiveCatalogue();
  });
});
