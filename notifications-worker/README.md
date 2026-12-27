# Civic Pulse — Free Push Notifications (Cloudflare Worker)

Ye chhota sa server (Cloudflare Worker) Civic Pulse app ke liye push
notifications bhejta hai — **bilkul free**, koi paid plan nahi chahiye.

App jab koi event hota hai (nayi report, worker assign, status change waghera)
to is Worker ko call karti hai. Worker pehle caller ka Firebase login token
verify karta hai, phir Firestore se khud decide karta hai ke notification
kis ko jani chahiye, aur FCM (Firebase Cloud Messaging) se bhej deta hai.
App kabhi recipient ya token choose nahi kar sakti — ye sab server-side hai,
is liye koi user kisi aur ko fake notification nahi bhej sakta.

## Events

| Event             | Caller (kon call kar sakta hai)        | Notification kis ko jati hai |
|-------------------|----------------------------------------|------------------------------|
| `new_report`      | Report banane wala citizen             | Sab authorized admins        |
| `worker_assigned` | Authorized admin                       | Assigned worker              |
| `status_changed`  | Assigned worker ya authorized admin    | Citizen                      |
| `work_submitted`  | Assigned worker                        | Sab authorized admins        |
| `task_declined`   | Worker (report Verified + unassigned) ya admin | Sab authorized admins |
| `report_resolved` | Authorized admin                       | Citizen                      |
| `report_rejected` | Authorized admin                       | Citizen                      |

Note (`task_declined`): jab worker task decline karta hai to report se
`assignedWorkerId` clear ho jata hai, is liye Worker caller ko report se
match nahi kar sakta. Is liye rule ye hai: caller approved Worker ho, report
ka status `Verified` ho aur koi worker assigned na ho (ya caller admin ho).
Risk bohat kam hai — is se sirf admins ko ek asli verified report ke baray
mein notification jati hai, koi data leak nahi hota.

## Setup (step by step, sirf ek dafa)

### 1. Cloudflare account banayein (free)
- https://dash.cloudflare.com/sign-up par free account banayein.
- Koi credit card nahi chahiye Workers free plan ke liye.

### 2. Wrangler install karein
Node.js installed hona chahiye (https://nodejs.org). Phir is folder mein:

```bash
cd notifications-worker
npm install        # wrangler devDependency ke tor par install ho jayega
```

Ya global: `npm i -g wrangler`. Aage ke commands mein `npx wrangler`
use kiya gaya hai — dono tareeqay theek hain.

### 3. Cloudflare login

```bash
npx wrangler login
```

Browser khulega, Allow kar dein.

### 4. Firebase Project ID set karein
`wrangler.toml` kholein aur ye line apni asal project id se badlein
(Firebase Console → Project settings → General → **Project ID**):

```toml
FIREBASE_PROJECT_ID = "YOUR_FIREBASE_PROJECT_ID"
```

### 5. Firebase service-account key lein
- Firebase Console → Project settings → **Service accounts** tab.
- **Generate new private key** par click karein → ek JSON file download hogi.

> ⚠️ **Ye file password jaisi hai.** Isay kabhi GitHub par upload na karein,
> kisi ko bhejein nahi, app ke code mein na dalein. `.gitignore` mein is
> tarah ki files pehle se blocked hain, lekin phir bhi khayal rakhein.
> Agar kabhi leak ho jaye to Firebase Console → Service accounts se purani
> key delete (rotate) karke nayi bana lein aur step 6 dobara karein.

### 6. Key ko Worker secret ke tor par save karein

```bash
npx wrangler secret put FIREBASE_SERVICE_ACCOUNT_JSON
```

Jab prompt aaye to download ki hui JSON file ka **poora content** paste
karke Enter dabayein. Ye key sirf Cloudflare ke paas encrypted rehti hai,
code mein kahin nahi hoti.

### 7. Deploy karein

```bash
npx wrangler deploy
```

Output mein Worker ka URL milega, kuch is tarah:
`https://civic-pulse-notifications.<aapka-subdomain>.workers.dev`

### 8. URL app mein dalein
Wo URL app ki file `lib/config/notification_config.dart` mein paste kar
dein (wahan jo placeholder/constant diya gaya ho, usay replace kar dein).

### 9. Test karein
Browser mein kholein:

```
https://civic-pulse-notifications.<aapka-subdomain>.workers.dev/health
```

`{"ok":true}` aana chahiye. Phir app se ek test report bana kar dekhein —
admin ke phone par notification aani chahiye (app band ho tab bhi).

## API

```
GET  /health  -> { "ok": true }

POST /notify
  Headers: Authorization: Bearer <Firebase ID token>
           Content-Type: application/json
  Body:    { "event": "new_report", "reportId": "<firestore report id>" }
  Reply:   { "ok": true, "sent": 2, "skipped": 1 }
```

`skipped` wo recipients hain jin ke paas `fcmToken` nahi hai ya token
purana/invalid (UNREGISTERED) ho gaya hai. Tokens kabhi response mein
wapas nahi bheje jatay.

## Free limits

- **Cloudflare Workers free plan:** 100,000 requests/day — Civic Pulse
  ke liye bohat zyada hai.
- **FCM:** notifications bhejna free hai, koi limit issue nahi.
- **Firestore:** Worker sirf chand reads karta hai per notification
  (report, caller, recipients) — Spark (free) plan ki daily quota ke
  andar asaani se rehta hai.

Koi paid plan, Blaze, ya Cloud Functions ki zaroorat nahi.

## Local check / test

```bash
npm run check   # node --check src/index.js (syntax check)
npm test        # chhotay helper tests (Firestore parsing, base64url)
npm run dev     # local dev server (wrangler dev) — optional
```

## Security notes

- Har request par Firebase ID token ki signature Google ki public keys
  (JWKS) se verify hoti hai; `aud`, `iss`, `exp`, `sub` bhi check hotay hain.
- Recipients hamesha Firestore data se server par decide hotay hain.
  Client agar body mein recipient/token bheje to ignore ho jata hai.
- Sirf report ke participants (citizen / assigned worker / authorized
  admin) hi event ke hisaab se call kar saktay hain.
- Service-account key sirf `wrangler secret` mein hai — code, repo aur
  app mein kahin nahi. Leak ho to foran rotate karein (step 5).
- `ALLOWED_ORIGIN` var se CORS restrict kiya ja sakta hai, lekin mobile
  app ke liye asal protection token verification hai, CORS nahi.
