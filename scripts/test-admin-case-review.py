from pathlib import Path
import re
source = (Path(__file__).resolve().parents[1] / 'public' / 'app.js').read_text(encoding='utf-8')
checks = {
    'admin role is detected in My cases': r'const admin = state\.user\?\.role === "Admin";',
    'My cases renders administrator review actions': r'complaintTable\(cases, admin\)',
    'review form accepts a selected complaint ID': r'async function openReviewForm\(selectedComplaintId = ""\)',
    'selected complaint is preselected in the review form': r'String\(item\.complaint_id\) === String\(selectedComplaintId\)',
    'Review action opens the form for its own complaint': r'openReviewForm\(action === "review" \? button\.dataset\.id : ""\)',
}
failed = []
for label, pattern in checks.items():
    if not re.search(pattern, source):
        failed.append(label)
        print('FAIL:', label)
    else:
        print('PASS:', label)
raise SystemExit(1 if failed else 0)
