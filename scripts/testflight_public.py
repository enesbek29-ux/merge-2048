#!/usr/bin/env python3
"""TestFlight herkese açık link kurulumu (App Store Connect API).

Ortam değişkenleri: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, BUNDLE_ID,
CONTACT_FIRST, CONTACT_LAST, CONTACT_EMAIL, CONTACT_PHONE, MODE (setup|status).
"""
import json, os, sys, time
import jwt, requests

API = "https://api.appstoreconnect.apple.com"
GROUP_NAME = "Herkese Açık"


def token():
    key = open(os.environ["ASC_KEY_PATH"]).read()
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


S = requests.Session()
S.headers["Authorization"] = f"Bearer {token()}"


def call(method, path, body=None, ok=(200, 201, 204)):
    r = S.request(method, API + path, json=body)
    if r.status_code not in ok:
        print(f"::error::{method} {path} -> {r.status_code}\n{r.text[:2000]}")
        sys.exit(1)
    return r.json() if r.text else {}


def main():
    mode = os.environ.get("MODE", "setup")
    bundle = os.environ["BUNDLE_ID"]
    app = call("GET", f"/v1/apps?filter[bundleId]={bundle}")["data"][0]
    app_id = app["id"]
    print("Uygulama:", app["attributes"]["name"], app_id)

    builds = call("GET", f"/v1/builds?filter[app]={app_id}&sort=-uploadedDate&limit=1")["data"]
    build = builds[0]
    bid = build["id"]
    print("Son derleme:", build["attributes"]["version"], build["attributes"]["processingState"])

    groups = call("GET", f"/v1/apps/{app_id}/betaGroups?limit=50")["data"]
    group = next((g for g in groups if g["attributes"]["name"] == GROUP_NAME), None)

    if mode == "adhoc-profile":
        certs = call("GET", "/v1/certificates?limit=200")["data"]
        dist = [c for c in certs if c["attributes"]["certificateType"] in ("DISTRIBUTION", "IOS_DISTRIBUTION")]
        for c in certs:
            a = c["attributes"]
            print("Sertifika:", a["certificateType"], a.get("displayName"), a.get("expirationDate"))
        devs = call("GET", "/v1/devices?limit=200")["data"]
        ios = [d for d in devs if d["attributes"]["platform"] == "IOS" and d["attributes"]["status"] == "ENABLED"]
        for d in ios:
            print("Cihaz:", d["attributes"]["name"], d["attributes"]["deviceClass"])
        bids = call("GET", f"/v1/bundleIds?filter[identifier]={bundle}")["data"]
        bundle_rid = next(b["id"] for b in bids if b["attributes"]["identifier"] == bundle)
        name = "MERGE 2048 Ad Hoc"
        for pr in call("GET", f"/v1/profiles?filter[name]={name}")["data"]:
            call("DELETE", f"/v1/profiles/{pr['id']}")
            print("Eski profil silindi")
        if not dist or not ios:
            print("::error::Dağıtım sertifikası ya da kayıtlı cihaz yok"); sys.exit(1)
        pr = call("POST", "/v1/profiles", {"data": {"type": "profiles",
             "attributes": {"name": name, "profileType": "IOS_APP_ADHOC"},
             "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bundle_rid}},
                               "certificates": {"data": [{"type": "certificates", "id": c["id"]} for c in dist]},
                               "devices": {"data": [{"type": "devices", "id": d["id"]} for d in ios]}}}})["data"]
        print("Ad Hoc profil oluşturuldu:", pr["attributes"]["name"], pr["attributes"]["profileState"])
        return

    if mode == "status":
        print("Derleme:", json.dumps(build["attributes"], ensure_ascii=False))
        print("Beta detay:", json.dumps(call("GET", f"/v1/builds/{bid}/buildBetaDetail")["data"]["attributes"]))
        for l in call("GET", f"/v1/apps/{app_id}/betaAppLocalizations")["data"]:
            print("Beta yerel:", json.dumps(l["attributes"], ensure_ascii=False))
        print("Uygulama:", json.dumps(app["attributes"], ensure_ascii=False))
        sub = call("GET", f"/v1/builds/{bid}/betaAppReviewSubmission", ok=(200, 404))
        state = (sub.get("data") or {}).get("attributes", {}).get("betaReviewState") if sub else None
        print("Beta inceleme durumu:", state)
        if group:
            print("Açık link:", group["attributes"].get("publicLink"))
        return

    # 1) Beta uygulama açıklaması ve geri bildirim e-postası
    desc = ("MERGE 2048 üç modlu bir bulmaca oyunudur: Klasik 2048, Connect 2248 ve Drop. "
            "Reklam, hesap ve takip yoktur; tamamen çevrimdışı çalışır.")
    email = os.environ["CONTACT_EMAIL"]
    locs = call("GET", f"/v1/apps/{app_id}/betaAppLocalizations")["data"]
    for locale in ("en-US", "tr"):
        ex = next((l for l in locs if l["attributes"]["locale"] == locale), None)
        attrs = {"description": desc if locale == "tr" else
                 "MERGE 2048 is a three-mode puzzle game: Classic 2048, Connect 2248 and Drop. "
                 "No ads, no accounts, no tracking; works fully offline.",
                 "feedbackEmail": email}
        if ex:
            call("PATCH", f"/v1/betaAppLocalizations/{ex['id']}",
                 {"data": {"type": "betaAppLocalizations", "id": ex["id"], "attributes": attrs}})
        else:
            attrs["locale"] = locale
            call("POST", "/v1/betaAppLocalizations", {"data": {"type": "betaAppLocalizations", "attributes": attrs,
                 "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}}, ok=(201, 409))
    print("Beta açıklaması tamam")

    # 2) Beta inceleme iletişim bilgisi
    det = call("GET", f"/v1/apps/{app_id}/betaAppReviewDetail")["data"]
    call("PATCH", f"/v1/betaAppReviewDetails/{det['id']}", {"data": {"type": "betaAppReviewDetails", "id": det["id"],
         "attributes": {"contactFirstName": os.environ["CONTACT_FIRST"], "contactLastName": os.environ["CONTACT_LAST"],
                        "contactEmail": email, "contactPhone": os.environ["CONTACT_PHONE"],
                        "demoAccountRequired": False,
                        "notes": "No sign-in needed. All three game modes are available from the Games tab."}}})
    print("İnceleme iletişim bilgisi tamam")

    # 3) Derleme için "Neyi test etmeli"
    bl = call("GET", f"/v1/builds/{bid}/betaBuildLocalizations")["data"]
    for locale, text in (("en-US", "Play all three modes (Classic, Connect, Drop) and share any bugs."),
                         ("tr", "Üç modu da (Klasik, Connect, Drop) oyna ve hataları bildir.")):
        ex = next((l for l in bl if l["attributes"]["locale"] == locale), None)
        if ex:
            call("PATCH", f"/v1/betaBuildLocalizations/{ex['id']}",
                 {"data": {"type": "betaBuildLocalizations", "id": ex["id"], "attributes": {"whatsNew": text}}})
        else:
            call("POST", "/v1/betaBuildLocalizations", {"data": {"type": "betaBuildLocalizations",
                 "attributes": {"locale": locale, "whatsNew": text},
                 "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}}, ok=(201, 409))
    print("Test notu tamam")

    # 4) Dış test grubu, açık link açık
    if not group:
        group = call("POST", "/v1/betaGroups", {"data": {"type": "betaGroups",
                     "attributes": {"name": GROUP_NAME, "publicLinkEnabled": True, "publicLinkLimitEnabled": False},
                     "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
    elif not group["attributes"].get("publicLinkEnabled"):
        group = call("PATCH", f"/v1/betaGroups/{group['id']}", {"data": {"type": "betaGroups", "id": group["id"],
                     "attributes": {"publicLinkEnabled": True}}})["data"]
    call("POST", f"/v1/betaGroups/{group['id']}/relationships/builds",
         {"data": [{"type": "builds", "id": bid}]}, ok=(204, 409))
    print("Grup hazır, derleme eklendi")

    # 5) Beta incelemeye gönder
    r = S.post(API + "/v1/betaAppReviewSubmissions", json={"data": {"type": "betaAppReviewSubmissions",
               "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}})
    if r.status_code in (201, 200):
        print("Beta incelemeye gönderildi:", r.json()["data"]["attributes"].get("betaReviewState"))
    elif r.status_code == 409:
        print("Zaten incelemede ya da onaylı:", r.text[:500])
    else:
        print(f"::error::İnceleme gönderimi {r.status_code}\n{r.text[:2000]}")
        sys.exit(1)

    group = call("GET", f"/v1/betaGroups/{group['id']}")["data"]
    print("AÇIK LİNK:", group["attributes"].get("publicLink"))


if __name__ == "__main__":
    main()
