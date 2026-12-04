#!/usr/bin/env python3
"""Open Tods to external TestFlight testers (public link) through the App Store Connect API.

Sets the beta test information (description, feedback email, privacy policy), the review contact
and notes, makes sure an external group "Public" with a public link exists, adds the newest
iOS and macOS builds to it with "What to Test", and submits them for TestFlight review.
Safe to run again: it updates what exists and skips what's already done.

Env: ASC_ISSUER_ID, ASC_KEY_ID, ASC_KEY_P8, BUNDLE_ID, BETA_DESCRIPTION, WHAT_TO_TEST,
     FEEDBACK_EMAIL, PRIVACY_URL, CONTACT_FIRST, CONTACT_LAST, CONTACT_PHONE, CONTACT_EMAIL, REVIEW_NOTES
"""
import json, os, time, urllib.request, urllib.error
import jwt  # PyJWT

E = os.environ
token = jwt.encode(
    {"iss": E["ASC_ISSUER_ID"], "iat": int(time.time()), "exp": int(time.time()) + 1200, "aud": "appstoreconnect-v1"},
    E["ASC_KEY_P8"], algorithm="ES256", headers={"kid": E["ASC_KEY_ID"], "typ": "JWT"},
)

def call(method, path, body=None, ok=(200, 201, 204)):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, data=data, method=method,
                                 headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        detail = e.read().decode()
        if e.code in ok:
            return None
        raise SystemExit(f"{method} {path} -> {e.code}\n{detail}")

def rel(kind, id_):
    return {"data": {"type": kind, "id": id_}}

app = call("GET", f"/v1/apps?filter[bundleId]={E['BUNDLE_ID']}")["data"][0]
app_id = app["id"]
print("app", app["attributes"]["name"], app_id)

# 1. Test information (what testers see in the invitation).
loc_attrs = {"description": E["BETA_DESCRIPTION"], "feedbackEmail": E["FEEDBACK_EMAIL"], "privacyPolicyUrl": E["PRIVACY_URL"]}
locs = call("GET", f"/v1/apps/{app_id}/betaAppLocalizations")["data"]
en = next((l for l in locs if l["attributes"]["locale"] == "en-US"), None)
if en:
    call("PATCH", f"/v1/betaAppLocalizations/{en['id']}", {"data": {"type": "betaAppLocalizations", "id": en["id"], "attributes": loc_attrs}})
else:
    call("POST", "/v1/betaAppLocalizations", {"data": {"type": "betaAppLocalizations",
         "attributes": {**loc_attrs, "locale": "en-US"}, "relationships": {"app": rel("apps", app_id)}}})
print("test information set")

# 2. Review contact and notes (seen only by Apple).
detail = call("GET", f"/v1/apps/{app_id}/betaAppReviewDetail")["data"]
call("PATCH", f"/v1/betaAppReviewDetails/{detail['id']}", {"data": {"type": "betaAppReviewDetails", "id": detail["id"], "attributes": {
    "contactFirstName": E["CONTACT_FIRST"], "contactLastName": E["CONTACT_LAST"], "contactPhone": E["CONTACT_PHONE"],
    "contactEmail": E["CONTACT_EMAIL"], "demoAccountRequired": False, "notes": E["REVIEW_NOTES"]}}})
print("review details set")

# 3. External group with a public link.
groups = call("GET", f"/v1/apps/{app_id}/betaGroups?limit=50")["data"]
group = next((g for g in groups if g["attributes"]["name"] == "Public" and not g["attributes"].get("isInternalGroup")), None)
if not group:
    group = call("POST", "/v1/betaGroups", {"data": {"type": "betaGroups", "attributes": {
        "name": "Public", "publicLinkEnabled": True, "publicLinkLimitEnabled": False, "feedbackEnabled": True},
        "relationships": {"app": rel("apps", app_id)}}})["data"]
elif not group["attributes"].get("publicLinkEnabled"):
    group = call("PATCH", f"/v1/betaGroups/{group['id']}", {"data": {"type": "betaGroups", "id": group["id"],
                 "attributes": {"publicLinkEnabled": True, "publicLinkLimitEnabled": False}}})["data"]
print("group Public", group["id"])

# 4. Newest valid build per platform: What to Test, add to the group, submit for review.
builds = call("GET", f"/v1/builds?filter[app]={app_id}&sort=-uploadedDate&limit=30&include=preReleaseVersion")
versions = {v["id"]: v["attributes"]["platform"] for v in builds.get("included", []) if v["type"] == "preReleaseVersions"}
picked = {}
for b in builds["data"]:
    platform = versions.get(b["relationships"]["preReleaseVersion"]["data"]["id"])
    if b["attributes"]["processingState"] == "VALID" and not b["attributes"].get("expired") and platform not in picked:
        picked[platform] = b
for platform, b in picked.items():
    bid = b["id"]
    print(f"{platform}: build {b['attributes']['version']} ({bid})")
    blocs = call("GET", f"/v1/builds/{bid}/betaBuildLocalizations")["data"]
    benl = next((l for l in blocs if l["attributes"]["locale"] == "en-US"), None)
    if benl:
        call("PATCH", f"/v1/betaBuildLocalizations/{benl['id']}", {"data": {"type": "betaBuildLocalizations", "id": benl["id"],
             "attributes": {"whatsNew": E["WHAT_TO_TEST"]}}})
    else:
        call("POST", "/v1/betaBuildLocalizations", {"data": {"type": "betaBuildLocalizations",
             "attributes": {"locale": "en-US", "whatsNew": E["WHAT_TO_TEST"]}, "relationships": {"build": rel("builds", bid)}}})
    call("POST", f"/v1/betaGroups/{group['id']}/relationships/builds", {"data": [{"type": "builds", "id": bid}]})
    sub = call("GET", f"/v1/builds/{bid}/betaAppReviewSubmission", ok=(200, 404))
    if sub and sub.get("data"):
        print("  already submitted:", sub["data"]["attributes"].get("betaReviewState"))
    else:
        call("POST", "/v1/betaAppReviewSubmissions", {"data": {"type": "betaAppReviewSubmissions",
             "relationships": {"build": rel("builds", bid)}}}, ok=(201, 409))
        print("  submitted for TestFlight review")

group = call("GET", f"/v1/betaGroups/{group['id']}")["data"]
print("public link:", group["attributes"].get("publicLink") or "(appears after the review is approved)")
