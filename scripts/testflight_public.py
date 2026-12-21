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


def soft(method, path, body=None):
    r = S.request(method, API + path, json=body)
    if r.status_code >= 300:
        print(f"  ! {method} {path} -> {r.status_code}: {r.text[:1500]}")
        return None
    return r.json() if r.text else {}


def metadata(app_id, bundle):
    meta = json.load(open("appstore/metadata.json"))
    # Uygulama içeriği hakları
    soft("PATCH", f"/v1/apps/{app_id}", {"data": {"type": "apps", "id": app_id,
         "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}})
    # App Info: kategori + adlar, alt başlık, gizlilik linki
    infos = call("GET", f"/v1/apps/{app_id}/appInfos")["data"]
    info = next((i for i in infos if i["attributes"].get("appStoreState") != "READY_FOR_SALE"), infos[0])
    soft("PATCH", f"/v1/appInfos/{info['id']}", {"data": {"type": "appInfos", "id": info["id"], "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "GAMES"}},
        "primarySubcategoryOne": {"data": {"type": "appCategories", "id": "GAMES_PUZZLE"}},
        "primarySubcategoryTwo": {"data": {"type": "appCategories", "id": "GAMES_BOARD"}}}}})
    print("Kategori: Oyunlar / Bulmaca, Masa")
    ilocs = {l["attributes"]["locale"]: l["id"] for l in call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]}
    for loc, m in meta["locales"].items():
        attrs = {"name": m["name"], "subtitle": m["subtitle"], "privacyPolicyUrl": meta["privacy"][loc]}
        if loc in ilocs:
            soft("PATCH", f"/v1/appInfoLocalizations/{ilocs[loc]}", {"data": {"type": "appInfoLocalizations", "id": ilocs[loc], "attributes": attrs}})
        else:
            attrs["locale"] = loc
            soft("POST", "/v1/appInfoLocalizations", {"data": {"type": "appInfoLocalizations", "attributes": attrs,
                 "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info["id"]}}}}})
        print("App Info dili:", loc)
    # Yaş sınırı: her şey "yok"
    ard = soft("GET", f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    if ard and ard.get("data"):
        cur = ard["data"]["attributes"]
        print("Yaş formu alanları:", sorted(cur.keys()))
        skip = {"kidsAgeBand", "ageRatingOverride", "ageRatingOverrideV2", "koreaAgeRatingOverride",
                "developerAgeRatingInfoUrl", "gracRatingClassificationNumber"}
        attrs = {k: (False if isinstance(v, bool) else "NONE") for k, v in cur.items() if k not in skip}
        for _ in range(4):
            r = S.patch(API + f"/v1/ageRatingDeclarations/{ard['data']['id']}", json={"data": {
                "type": "ageRatingDeclarations", "id": ard["data"]["id"], "attributes": attrs}})
            if r.status_code < 300:
                break
            flipped = 0
            for e in r.json().get("errors", []):
                k = e.get("source", {}).get("pointer", "").rsplit("/", 1)[-1]
                if k in attrs and "BOOLEAN" in e.get("detail", ""):
                    attrs[k] = False; flipped += 1
                elif k in attrs and "STRING" in e.get("detail", "") and "Expected a STRING" in e.get("detail", ""):
                    attrs[k] = "NONE"; flipped += 1
            if not flipped:
                print("  ! yaş formu:", r.text[:1500]); break
        else:
            print("  ! yaş formu tamamlanamadı")
        print("Yaş formu gönderildi")
    # Sürüm 1.0
    ver = next(v for v in call("GET", f"/v1/apps/{app_id}/appStoreVersions?limit=5")["data"]
               if v["attributes"]["versionString"] == "1.0")
    soft("PATCH", f"/v1/appStoreVersions/{ver['id']}", {"data": {"type": "appStoreVersions", "id": ver["id"],
         "attributes": {"copyright": meta["copyright"], "releaseType": "AFTER_APPROVAL"}}})
    vlocs = {l["attributes"]["locale"]: l["id"] for l in call("GET", f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")["data"]}
    for loc, m in meta["locales"].items():
        attrs = {"description": m["description"], "keywords": m["keywords"], "promotionalText": m["promotionalText"],
                 "supportUrl": meta["supportUrl"], "marketingUrl": meta["supportUrl"]}
        if loc in vlocs:
            soft("PATCH", f"/v1/appStoreVersionLocalizations/{vlocs[loc]}", {"data": {"type": "appStoreVersionLocalizations", "id": vlocs[loc], "attributes": attrs}})
        else:
            attrs["locale"] = loc
            soft("POST", "/v1/appStoreVersionLocalizations", {"data": {"type": "appStoreVersionLocalizations", "attributes": attrs,
                 "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
        print("Sürüm dili:", loc)
    # Derleme bağla (en yeni geçerli derleme)
    b = call("GET", f"/v1/builds?filter[app]={app_id}&filter[processingState]=VALID&sort=-uploadedDate&limit=1")["data"][0]
    soft("PATCH", f"/v1/appStoreVersions/{ver['id']}/relationships/build", {"data": {"type": "builds", "id": b["id"]}})
    print("Derleme bağlandı:", b["attributes"]["version"])
    # İnceleme iletişim bilgisi
    rd = S.get(API + f"/v1/appStoreVersions/{ver['id']}/appStoreReviewDetail")
    attrs = {"contactFirstName": os.environ["CONTACT_FIRST"], "contactLastName": os.environ["CONTACT_LAST"],
             "contactEmail": os.environ["CONTACT_EMAIL"], "contactPhone": os.environ.get("CONTACT_PHONE") or "+90 538 963 5067",
             "demoAccountRequired": False,
             "notes": "No sign-in is required. Game Center sign-in is optional and only used for leaderboards."}
    if rd.status_code == 200 and rd.json().get("data"):
        rid = rd.json()["data"]["id"]
        soft("PATCH", f"/v1/appStoreReviewDetails/{rid}", {"data": {"type": "appStoreReviewDetails", "id": rid, "attributes": attrs}})
    else:
        soft("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": attrs,
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
    print("İnceleme iletişim bilgisi tamam")
    # Fiyat: ücretsiz
    pts = soft("GET", f"/v1/apps/{app_id}/appPricePoints?filter[territory]=USA&limit=200")
    if pts:
        free = next((p for p in pts["data"] if p["attributes"]["customerPrice"] in ("0", "0.0", "0.00")), None)
        if free:
            r = soft("POST", "/v1/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {
                "app": {"data": {"type": "apps", "id": app_id}},
                "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
                "manualPrices": {"data": [{"type": "appPrices", "id": "${price1}"}]}}},
                "included": [{"type": "appPrices", "id": "${price1}", "attributes": {"startDate": None},
                              "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})
            print("Fiyat: ücretsiz", "tamam" if r is not None else "hata")
    # Satış bölgeleri: tümü
    terrs = call("GET", "/v1/territories?limit=200")["data"]
    r = soft("POST", "/v2/appAvailabilities", {"data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
         "relationships": {"app": {"data": {"type": "apps", "id": app_id}},
                           "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": f"${{t{t['id']}}}"} for t in terrs]}}},
         "included": [{"type": "territoryAvailabilities", "id": f"${{t{t['id']}}}", "attributes": {"available": True},
                       "relationships": {"territory": {"data": {"type": "territories", "id": t["id"]}}}} for t in terrs]})
    print("Bölgeler:", len(terrs), "tamam" if r is not None else "hata (zaten ayarlı olabilir)")


def upload_screenshots(app_id):
    import glob, hashlib
    ver = next(v for v in call("GET", f"/v1/apps/{app_id}/appStoreVersions?limit=5")["data"]
               if v["attributes"]["versionString"] == "1.0")
    vlocs = {l["attributes"]["locale"]: l["id"] for l in
             call("GET", f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")["data"]}
    kinds = {"iphone": "APP_IPHONE_67", "ipad": "APP_IPAD_PRO_3GEN_129"}
    folder_locale = {"en": "en-US", "tr": "tr"}
    for lang, loc in folder_locale.items():
        if loc not in vlocs:
            continue
        sets = {x["attributes"]["screenshotDisplayType"]: x["id"] for x in
                call("GET", f"/v1/appStoreVersionLocalizations/{vlocs[loc]}/appScreenshotSets")["data"]}
        for kind, dtype in kinds.items():
            files = sorted(glob.glob(f"appstore/screenshots/{lang}/{kind}/*.png"))[:10]
            if not files:
                continue
            if dtype in sets:
                for old in call("GET", f"/v1/appScreenshotSets/{sets[dtype]}/appScreenshots")["data"]:
                    call("DELETE", f"/v1/appScreenshots/{old['id']}")
                set_id = sets[dtype]
            else:
                set_id = call("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": dtype},
                    "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vlocs[loc]}}}}})["data"]["id"]
            for f in files:
                data = open(f, "rb").read()
                shot = call("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots",
                    "attributes": {"fileName": os.path.basename(f), "fileSize": len(data)},
                    "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}}}})["data"]
                for op in shot["attributes"]["uploadOperations"]:
                    chunk = data[op["offset"]: op["offset"] + op["length"]]
                    headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
                    r = requests.request(op["method"], op["url"], data=chunk, headers=headers)
                    if r.status_code >= 300:
                        print("::error::parça yüklenemedi", r.status_code, r.text[:300]); sys.exit(1)
                call("PATCH", f"/v1/appScreenshots/{shot['id']}", {"data": {"type": "appScreenshots", "id": shot["id"],
                    "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
                print("Yüklendi:", loc, kind, os.path.basename(f))


def inspect_all():
    for a in call("GET", "/v1/apps?limit=50")["data"]:
        print("==", a["attributes"]["name"], a["attributes"]["bundleId"], a["attributes"]["primaryLocale"])
        for info in call("GET", f"/v1/apps/{a['id']}/appInfos")["data"]:
            for l in call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]:
                at = l["attributes"]
                print("  info", at["locale"], "| privacy:", at.get("privacyPolicyUrl"), "| subtitle:", at.get("subtitle"))
        for v in call("GET", f"/v1/apps/{a['id']}/appStoreVersions?limit=3")["data"]:
            print("  version", v["attributes"]["versionString"], v["attributes"].get("appStoreState") or v["attributes"].get("appVersionState"))
            for l in call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"]:
                at = l["attributes"]
                print("    loc", at["locale"], "| support:", at.get("supportUrl"), "| marketing:", at.get("marketingUrl"))


def submit_for_review(app_id):
    ver = next(v for v in call("GET", f"/v1/apps/{app_id}/appStoreVersions?limit=5")["data"]
               if v["attributes"]["versionString"] == "1.0")
    print("Sürüm durumu:", ver["attributes"]["appStoreState"])
    b = S.get(API + f"/v1/appStoreVersions/{ver['id']}/build").json().get("data")
    if not b:
        print("::error::Sürüme bağlı derleme yok"); sys.exit(1)
    print("Derleme:", b["attributes"]["version"], "şifreleme:", b["attributes"].get("usesNonExemptEncryption"))
    if b["attributes"].get("usesNonExemptEncryption") is None:
        soft("PATCH", f"/v1/builds/{b['id']}", {"data": {"type": "builds", "id": b["id"],
             "attributes": {"usesNonExemptEncryption": False}}})
    open_subs = [x for x in call("GET", f"/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS")["data"]
                 if x["attributes"]["state"] == "READY_FOR_REVIEW"]
    if open_subs:
        sub_id = open_subs[0]["id"]
    else:
        sub_id = call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions",
            "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]["id"]
    items = call("GET", f"/v1/reviewSubmissions/{sub_id}/items")["data"]
    if not items:
        call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                              "appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
    r = call("PATCH", f"/v1/reviewSubmissions/{sub_id}", {"data": {"type": "reviewSubmissions", "id": sub_id,
             "attributes": {"submitted": True}}})
    print("İncelemeye gönderildi:", r["data"]["attributes"]["state"])


def main():
    mode = os.environ.get("MODE", "setup")
    if mode == "inspect":
        inspect_all()
        return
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

    if mode == "submit":
        submit_for_review(app_id)
        return

    if mode == "screenshots":
        upload_screenshots(app_id)
        return

    if mode == "metadata":
        metadata(app_id, bundle)
        return

    if mode == "gamecenter":
        # 1) Bundle ID'de Game Center yeteneği
        bids = call("GET", f"/v1/bundleIds?filter[identifier]={bundle}&include=bundleIdCapabilities")
        b = next(x for x in bids["data"] if x["attributes"]["identifier"] == bundle)
        caps = [i["attributes"]["capabilityType"] for i in bids.get("included", []) if i["type"] == "bundleIdCapabilities"]
        print("Yetenekler:", caps)
        if "GAME_CENTER" not in caps:
            call("POST", "/v1/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities",
                 "attributes": {"capabilityType": "GAME_CENTER"},
                 "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": b["id"]}}}}}, ok=(201, 409))
            print("Game Center yeteneği eklendi")
        # 2) Uygulamanın Game Center kaydı
        r = S.get(API + f"/v1/apps/{app_id}/gameCenterDetail")
        if r.status_code == 200 and r.json().get("data"):
            gcd = r.json()["data"]["id"]
        else:
            gcd = call("POST", "/v1/gameCenterDetails", {"data": {"type": "gameCenterDetails",
                  "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]["id"]
        print("Game Center kaydı:", gcd)
        existing = {l["attributes"]["vendorIdentifier"]: l["id"] for l in
                    call("GET", f"/v1/gameCenterDetails/{gcd}/gameCenterLeaderboards?limit=50")["data"]}
        names = {"classic": ("Classic 2048", "Klasik 2048"), "connect": ("Connect 2248", "Connect 2248"),
                 "drop": ("Drop Mode", "Drop Modu")}
        for game, (en, tr) in names.items():
            vid = f"merge2048.{game}.best"
            if vid in existing:
                lid = existing[vid]
                print("Var:", vid)
            else:
                lid = call("POST", "/v1/gameCenterLeaderboards", {"data": {"type": "gameCenterLeaderboards",
                      "attributes": {"defaultFormatter": "INTEGER", "referenceName": f"{en} Best Score",
                                     "vendorIdentifier": vid, "submissionType": "BEST_SCORE", "scoreSortType": "DESC"},
                      "relationships": {"gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": gcd}}}}})["data"]["id"]
                print("Oluşturuldu:", vid)
            locs = {l["attributes"]["locale"] for l in
                    call("GET", f"/v1/gameCenterLeaderboards/{lid}/localizations")["data"]}
            for locale, name in (("en-US", en), ("tr", tr)):
                if locale not in locs:
                    call("POST", "/v1/gameCenterLeaderboardLocalizations", {"data": {"type": "gameCenterLeaderboardLocalizations",
                         "attributes": {"locale": locale, "name": name, "formatterSuffix": " pts" if locale == "en-US" else " puan",
                                        "formatterSuffixSingular": " pt" if locale == "en-US" else " puan"},
                         "relationships": {"gameCenterLeaderboard": {"data": {"type": "gameCenterLeaderboards", "id": lid}}}}})
                    print("  dil eklendi:", locale)
        return

    if mode == "appstore-profile":
        certs = call("GET", "/v1/certificates?limit=200")["data"]
        dist = [c for c in certs if c["attributes"]["certificateType"] in ("DISTRIBUTION", "IOS_DISTRIBUTION")]
        bids = call("GET", f"/v1/bundleIds?filter[identifier]={bundle}")["data"]
        bundle_rid = next(b["id"] for b in bids if b["attributes"]["identifier"] == bundle)
        name = "MERGE 2048 App Store"
        for pr in call("GET", f"/v1/profiles?filter[name]={name}")["data"]:
            call("DELETE", f"/v1/profiles/{pr['id']}")
            print("Eski profil silindi")
        pr = call("POST", "/v1/profiles", {"data": {"type": "profiles",
             "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
             "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bundle_rid}},
                               "certificates": {"data": [{"type": "certificates", "id": c["id"]} for c in dist]}}}})["data"]
        print("App Store profil oluşturuldu:", pr["attributes"]["name"], pr["attributes"]["profileState"])
        return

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
