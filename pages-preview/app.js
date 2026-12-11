(() => {
  const API_BASE = "https://fareline-production.up.railway.app/api.php?path=";

  const toggle = document.querySelector(".menu-toggle");
  const navigation = document.querySelector("#primary-nav");

  if (toggle && navigation) {
    const closeMenu = () => {
      toggle.setAttribute("aria-expanded", "false");
      navigation.classList.remove("is-open");
    };

    toggle.addEventListener("click", () => {
      const isOpen = toggle.getAttribute("aria-expanded") === "true";
      toggle.setAttribute("aria-expanded", String(!isOpen));
      navigation.classList.toggle("is-open", !isOpen);
    });

    navigation.querySelectorAll("a").forEach((link) => {
      link.addEventListener("click", closeMenu);
    });

    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape") {
        closeMenu();
        toggle.focus();
      }
    });
  }

  const byId = (id) => document.getElementById(id);

  async function fetchItems(resource) {
    const response = await fetch(API_BASE + encodeURIComponent(resource), {
      method: "GET",
      headers: { Accept: "application/json" },
      cache: "no-store",
    });

    if (!response.ok) {
      throw new Error(resource + " query returned HTTP " + response.status);
    }

    if (!response.headers.get("content-type")?.includes("application/json")) {
      throw new Error(resource + " query did not return JSON.");
    }

    const payload = await response.json();
    if (!payload || !Array.isArray(payload.items)) {
      throw new Error(resource + " query returned an invalid result.");
    }

    return payload.items;
  }

  function setText(id, value) {
    const element = byId(id);
    if (element) element.textContent = value;
  }

  function formatMoney(value) {
    const amount = Number(value);
    return Number.isFinite(amount) ? "Tk " + amount.toFixed(2) : "—";
  }

  function formatDate(value) {
    if (!value) return "Not provided";
    const date = new Date(String(value) + "T00:00:00");
    if (Number.isNaN(date.getTime())) return String(value);
    return new Intl.DateTimeFormat("en-BD", {
      day: "numeric",
      month: "short",
      year: "numeric",
    }).format(date);
  }

  function formatCheckedAt() {
    return new Intl.DateTimeFormat("en-BD", {
      dateStyle: "medium",
      timeStyle: "short",
    }).format(new Date());
  }

  function createElement(tag, className, text) {
    const element = document.createElement(tag);
    if (className) element.className = className;
    if (text !== undefined && text !== null) element.textContent = String(text);
    return element;
  }

  function renderFareCards(fares) {
    const container = byId("liveFareCards");
    if (!container) return;

    container.replaceChildren();
    const uniqueRoutes = new Set();
    const examples = fares.filter((fare) => {
      const name = String(fare.route_name || "");
      if (!name || uniqueRoutes.has(name)) return false;
      uniqueRoutes.add(name);
      return true;
    }).slice(0, 3);

    if (examples.length === 0) {
      container.appendChild(createElement("article", "fare-card", "No active fare records were returned by MySQL."));
      container.setAttribute("aria-busy", "false");
      return;
    }

    examples.forEach((fare) => {
      const card = createElement("article", "fare-card");
      card.appendChild(createElement("span", "fare-card-label", "Stored MySQL fare"));

      const title = createElement("h3", "", fare.route_name);
      card.appendChild(title);

      const stops = createElement("div", "fare-stops");
      stops.appendChild(createElement("span", "", fare.boarding_stop));
      stops.appendChild(createElement("span", "", "→"));
      stops.appendChild(createElement("span", "", fare.destination_stop));
      card.appendChild(stops);

      const bottom = createElement("div", "fare-card-bottom");
      const price = createElement("div", "fare-price");
      price.appendChild(createElement("small", "", "BDT"));
      price.appendChild(document.createTextNode(" " + formatMoney(fare.approved_fare)));
      bottom.appendChild(price);

      const effective = createElement("div", "fare-effective");
      effective.appendChild(document.createTextNode("Effective from"));
      effective.appendChild(createElement("br"));
      effective.appendChild(createElement("b", "", formatDate(fare.effective_from)));
      bottom.appendChild(effective);

      card.appendChild(bottom);
      container.appendChild(card);
    });

    container.setAttribute("aria-busy", "false");
  }

  let refreshInProgress = false;

  async function refreshCatalogue() {
    if (refreshInProgress) return;
    refreshInProgress = true;

    const cards = byId("liveFareCards");
    if (cards) cards.setAttribute("aria-busy", "true");

    try {
      const results = await Promise.all([
        fetchItems("routes"),
        fetchItems("stops"),
        fetchItems("fares"),
      ]);
      const routes = results[0];
      const stops = results[1];
      const fares = results[2];

      setText("liveRouteCount", routes.length.toLocaleString("en-BD"));
      setText("liveStopCount", stops.length.toLocaleString("en-BD"));

      const firstFare = fares[0];
      if (firstFare) {
        setText("heroFareBoarding", firstFare.boarding_stop || "—");
        setText("heroFareDestination", firstFare.destination_stop || "—");
        setText("heroFareRouteName", firstFare.route_name || "Stored route fare");
        setText("heroFarePrice", formatMoney(firstFare.approved_fare));
        setText("heroFareDate", "Effective from " + formatDate(firstFare.effective_from));
      } else {
        setText("heroFareBoarding", "No active fares");
        setText("heroFareDestination", "available");
        setText("heroFareRouteName", "No current fare record was returned by MySQL.");
        setText("heroFarePrice", "—");
        setText("heroFareDate", "No active fare records");
      }

      renderFareCards(fares);

      const checkedAt = formatCheckedAt();
      setText("catalogueUpdated", "Connected · " + checkedAt);
      setText("footerCatalogueStatus", "Updated " + checkedAt);
      setText(
        "catalogueStatus",
        "Live MySQL query successful: " +
          routes.length.toLocaleString("en-BD") + " routes, " +
          stops.length.toLocaleString("en-BD") + " stops, and " +
          fares.length.toLocaleString("en-BD") + " active route-level full-route fare summaries. " +
          "This page checks again every 30 seconds while open."
      );
    } catch (error) {
      setText("liveRouteCount", "—");
      setText("liveStopCount", "—");
      setText("heroFareBoarding", "Live data");
      setText("heroFareDestination", "unavailable");
      setText("heroFareRouteName", "The production database could not be reached.");
      setText("heroFarePrice", "—");
      setText("heroFareDate", "Open the live application to retry.");
      setText("catalogueUpdated", "Connection unavailable");
      setText("footerCatalogueStatus", "Connection unavailable");
      setText(
        "catalogueStatus",
        "The live catalogue could not be loaded from MySQL. Open the live Fareline application and refresh this page to try again. " +
          (error instanceof Error ? error.message : "")
      );

      if (cards) {
        cards.replaceChildren();
        const card = createElement("article", "fare-card");
        card.appendChild(createElement("span", "fare-card-label", "Database connection"));
        card.appendChild(createElement("h3", "", "Live records are unavailable"));
        card.appendChild(createElement("div", "fare-stops", "No cached or hardcoded fares are displayed."));
        cards.appendChild(card);
        cards.setAttribute("aria-busy", "false");
      }
    } finally {
      refreshInProgress = false;
    }
  }

  refreshCatalogue();
  window.setInterval(refreshCatalogue, 30000);
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) refreshCatalogue();
  });
})();
