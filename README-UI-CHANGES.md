# CivicPulse — UI Update (Fresh Civic Design)

Assalam-o-Alaikum Muhammad! Ye sirf **UI/design update** hai. App ki functionality bilkul waisi hi hai jaisi pehle thi.

## v11 — Facebook/Google users email verification mein nahi phansenge

Facebook se signup karne par profile banne ke baad app "Check Your Email" wali screen par rok deti thi aur email ati bhi nahi thi. Wajah ye thi ke email verification ka gate sab users par lag raha tha, halanke Facebook/Google user ko un ka provider pehle hi verify kar chuka hota hai.

Ab:
- **Facebook/Google user** seedha dashboard par jayega, verification screen nahi ayegi.
- **Email/password user** ke liye verification wesay hi hai — signup par verification email bheji jati hai, aur waiting screen par saaf likha hai ke email na mile to **Resend** dabao.
- Firestore rules bhi update hain taake Facebook/Google user report waghera kar sakay. **Ek dafa Firebase Console mein nayi `firestore.rules` publish karni hai** (Firestore Database → Rules → poori file paste → Publish), warna Facebook user ka data save/read ruk sakta hai.

App dobara build kar ke Facebook se login kar ke dekho — seedha dashboard ana chahiye.

## v10 — Android build fix (FacebookSdk error)

v9 build mein `MainActivity.kt` par `Unresolved reference 'FacebookSdk'` ka error ata tha. Woh manual Facebook SDK initialization hata di gayi hai — ab SDK manifest ki meta-data (App ID + Client Token jo strings.xml mein hain) se khud auto-initialize hota hai, yehi sahi tareeqa hai. Ab `flutter build apk --debug` dobara chalao, ye error nahi ayega. Baqi sab waisa hi hai; FACEBOOK-SETUP.md ke baqi steps (Android platform/key hash, Firebase Facebook ON, redirect URI) wesay hi karne hain.

## v9 — Facebook App ID + Client Token code mein lag gaye

Tumhari asli Facebook **App ID** aur **Client Token** app ki file `android/app/src/main/res/values/strings.xml` mein daal diye gaye hain. Ab code ki taraf se Facebook login poori tarah tayyar hai.

**Sirf ye 3 kaam baqi hain (FACEBOOK-SETUP.md mein tafseel hai):**
1. Meta app mein Android platform: package `com.example.civic_pulse`, class `com.example.civic_pulse.MainActivity`, aur apne computer se nikala hua **key hash**.
2. Firebase Console → Authentication → Facebook ON karo, App ID + **App Secret** dalo, aur wahan se mila **OAuth redirect URI** copy kar ke Meta app ke Facebook Login settings mein **Valid OAuth Redirect URIs** mein paste karo.
3. App dobara build kar ke phone par Facebook login test karo.

App Secret kabhi chat ya GitHub par mat bhejna — woh sirf Firebase mein dalna hai.

## v8 — Facebook login fix

Facebook login is liye kaam nahi kar raha tha ke app mein asli Facebook App ID hi nahi thi (placeholder tha) aur Android config band thi. Ab code ki taraf se sab tayyar hai: Login aur Signup dono screens par Facebook button kaam karega, pehli dafa aane wala user Complete Profile se Citizen/Worker banega (Google ki tarah), purana user seedha dashboard par jayega.

**Tumhein sirf ek dafa setup karna hai** — project ki **FACEBOOK-SETUP.md** file mein Roman Urdu mein step by step likha hai: Meta par app banana, Firebase mein Facebook ON karna, aur `android/app/src/main/res/values/strings.xml` mein App ID + Client Token paste karna. Jab tak ye nahi karo ge, Facebook button sirf "not configured yet" ka message dega, app crash nahi hogi. App Secret kabhi chat ya GitHub par mat bhejna.

## v7 — Welcome screen (first launch)

App pehli dafa khulay to onboarding se pehle ek **Welcome screen** ayegi: upar CivicPulse logo, beech mein theme wali city image (citizen report kar raha hai, worker street light theek kar raha hai), neeche tagline aur **Get Started** button. Button dabane par onboarding screens chalengi.

- Ye screen sirf pehli dafa ayegi. Jo user onboarding complete kar chuka hai ya login hai, usay dobara nahi ayegi.
- **Test karne ke liye:** phone par app ka data clear karo (Settings → Apps → CivicPulse → Storage → Clear data) ya app uninstall kar ke dobara install karo, phir app kholo — Welcome screen sab se pehle ayegi.

## Kya change hua hai (sirf design)

- **Fresh Civic colors:** deep teal `#0B6B5B` primary, emerald `#10B981` accent, amber priority/warning ke liye, off-white background. Dark mode bhi polish kiya gaya hai (dark teal background, same accent colors).
- **Cards aur buttons:** white cards zyada gol corners (radius 20) aur soft shadow ke saath, buttons radius 16 aur height 54 — mobile par tap karna asaan.
- **Inputs:** filled fields, gol corners, teal focus border.
- **Status colors har jagah same:** Reported/Pending = amber, Verified = blue, Assigned = purple, Accepted/In Progress = teal, Submitted for verification = orange, Resolved = green, Rejected = red. Citizen, Admin aur Worker — teeno ko ek hi status ek hi rang mein dikhega.
- **Splash screen:** deep teal gradient, logo circle aur "pulse" line. (Pehle logo white background par white tha, ab sahi dikhega.)
- **Onboarding:** hero card par halka teal gradient, screen height ke hisaab se size adjust hota hai.
- **Login/Signup:** saaf form, social buttons ki height barabar, role cards (Citizen/Worker) par icon circle aur selected state clear.
- **Citizen home:** "Report an Issue" hero card zyada gol aur prominent, stat cards par rang-birange icon circles, labels chhoti screen par cut nahi honge.
- **Category screen:** har category ka apna rang aur bara icon, tiles ki height fix hai taake text overflow na ho.
- **Report flow:** upar step progress bar (1/5 ... 5/5) — Category → Details → Photo → Location → Review.
- **Admin/Worker dashboards:** welcome card teal gradient mein, KPI/stat cards ke icon circles, assign-worker screen par selected worker ki teal border aur green availability dot.
- **Notifications, report list, timeline, empty states:** status ke rang ke icon circles, current timeline step bold aur rang mein, khaali screens par bara icon circle.

## Overflow (layout error) se bachao

- Chhoti screen (320dp width) aur bare system font (1.3x tak) par test kiya gaya hai — `test/ui_overflow_test.dart`.
- App text size ko safe limit (0.85x–1.3x) mein rakhti hai, taake phone ki font setting bohat bari ho to bhi layout na toote.
- Grid cards ki height fix kar di hai, lambe button labels auto chhote ho jate hain, lambe titles/labels "..." ke saath cut ho jate hain, AppBar title aur bottom navigation labels bhi safe hain.

## Kya bilkul change NAHI hua

- **Database:** Firestore collections, fields aur rules bilkul same hain. `firestore.rules`, `firebase.json` aur `functions/` ko haath nahi lagaya.
- **Functionality:** navigation, login/signup, report banana, assign karna, status update — sab flow pehle jaisa hi hai. `lib/services/` aur `lib/models/` mein koi change nahi.
- **GitHub:** kuch bhi edit, commit, push ya upload nahi kiya gaya. Ye copy sirf local hai, sirf aap ke liye.

## Mobile par run kaise karein

1. Is folder ko apne computer par unzip karein aur terminal mein folder kholein.
2. Phone ko USB se connect karein (USB debugging on ho), ya emulator chalayein.
3. Ye commands chalayein:

```bash
flutter pub get
flutter devices
flutter run
```

Agar pehli dafa run kar rahe hain to `flutter doctor` se check kar lein ke Android setup theek hai. App pehle ki tarah hi login hogi — aap ka existing data aur accounts bilkul same rahenge.

## Dusri update (v2) — safai, sidebar aur theme button

- **Irrelevant files remove:** root mein pari 44 purani log/analyze/test output `.txt` files, `analyze_errors.ps1`, `temp_analyze.bat`, purani dev notes (`FIX_SUMMARY.md`, `TESTING_CHECKLIST.md`, `VERIFICATION_OUTPUT.md`) aur ek dead temp screen (`accept_reject_task_screen_temp.dart`, jo kahin import nahi hoti thi) hata di gayi hain — kul takreeban **2.2 MB** space bacha. App ki asal files, platform folders, assets, tests aur Firebase files sab waisay hi hain.
- **Sidebar (drawer) naya design:** Citizen, Admin aur Worker — teeno sidebars ab ek jaisay Fresh Civic style mein hain: upar teal gradient header (photo, naam, email, role), menu items rang-birange icon circles ke saath, selected item highlight hota hai, Logout neeche red mein. Beech wali extra divider lines hata di gayi hain, un ki jagah chhote section labels (MENU / GENERAL) hain. Menu items aur un ka kaam bilkul pehle jaisa hai.
- **Double theme button fix:** Worker ke "Assigned Tasks" tab par do theme buttons aa rahe thay (ek dashboard ki top bar mein, ek screen ki apni top bar mein) — ab sirf ek hai. Settings screen par bhi top bar aur neeche card mein do theme icons thay — ab sirf ek button hai, Appearance card mein. Baaki screens check ki gayi hain, wahan pehle se ek hi button hai.
- **Rules/functionality:** is update mein bhi database, Firestore rules, login, navigation aur koi existing rule change nahi hua. GitHub par kuch edit/upload nahi kiya gaya.
- **Check:** `flutter analyze` mein 0 errors, aur saaray 116 tests pass hain, jin mein chhoti screen (320dp) par overflow tests bhi shamil hain.

## Next step (baad mein) — Notifications

Agla plan: **free Firebase push notifications** add karna, taake app band ho tab bhi har role (Citizen / Admin / Worker) ko us ke relevant notification mil jaye — masalan citizen ko report status update, admin ko nayi report, worker ko naya assigned task. Sirf free Firebase services use hongi, koi paid plan nahi. Ye abhi add nahi kiya gaya, sirf plan hai.


---

# v3 Update — Speed Fixes + Free Push Notifications + Statistics Screen

Assalam-o-Alaikum Muhammad! v3 mein teen cheezein hain. **Data bilkul delete nahi hua** aur visibility waisi hi hai: Admin sab data dekhta hai, Citizen sirf apni reports + city overview, Worker sirf apni assigned reports + department overview. GitHub par kuch edit/upload nahi hua.

## 1) Speed / reliability fixes

- **Worker "Decline Task" (pehle Reject) ab hang nahi hoga.** Pehle rules worker ko reject karne hi nahi dete thay, is liye button "Updating..." par atak jata tha. Ab decline karne se report **wapas "Verified" ho kar Admin queue mein chali jati hai** taake Admin kisi aur worker ko assign kar sake. Citizen ki report reject **nahi** hoti. Decline ki reason history mein save hoti hai.
- **Completed work submit ab "Accepted" status se bhi ho jata hai** (pehle sirf "In progress" se hota tha, warna "try again" aa jata tha). Agar status submit ke qabil na ho to ab wazeh message aayega ke current status kya hai aur kya karna hai.
- Har status action (Accept, Decline, Submit, Admin approve/send-back, assign, report submit) mein **try/catch + 15 second timeout** hai. Spinner hamesha rukega aur asli wajah wala message aayega (internet, permission, ya rules deploy na honay ki taraf ishara).
- **All Incidents** ab pehle newest 100 reports load karta hai, neechay **"Load more reports"** button se purani reports bhi milti rehti hain — koi data chhupa nahi. Search/filter loaded reports par lagta hai.
- Incident Details aur Verify Completed Work screens ab **sirf usi ek report** ko load karti hain (pehle saari reports load hoti theen).
- Photos pick karte waqt **compress** hoti hain (max 1280px, quality 70) taake app slow na ho.
- "Mark all notifications as read" sirf unread notifications update karta hai.
- Note: submit-work screen ki before/after photos abhi bhi **sirf phone par rehti hain, upload nahi hoti** (Firebase Storage paid plan maangta hai, is liye nahi lagaya). Screen par ye wazeh likha hai. Note aur status Admin ko submit ho jata hai.
- Performance test hamesha **release/profile build** mein karein; debug build khud slow hota hai.

### ⚠️ Zaroori: updated Firestore rules deploy karein

Decline/submit fix ke liye `firestore.rules` mein chhoti, targeted changes ki gayi hain (worker decline transition, Accepted se submit, assignment Declined mark karna, history aur worker→citizen notification ki ijazat). Baqi saari protections waisi hi hain, koi rule open nahi kiya gaya.

**Aap ko khud deploy karna hoga:** Firebase Console → Firestore Database → Rules → is project ki `firestore.rules` file ka poora content paste karein → Publish. Jab tak naye rules publish nahi honge, Decline aur Accepted-se-Submit permission error de sakte hain (app ab wazeh message degi, hang nahi hogi).

## 2) Free push notifications (app band ho tab bhi)

- **FCM (Firebase Cloud Messaging) bilkul free hai** — koi paid Firebase plan (Blaze) nahi chahiye, Cloud Functions bhi nahi use hue.
- Push bhejne ke liye `notifications-worker/` folder mein ek **free Cloudflare Worker** ka code diya hai. Jab tak aap use deploy kar ke us ka URL app mein nahi daalte, **closed-app push nahi aayegi** — lekin **in-app Notifications screen ab asli data dikhati hai** (demo data hata diya gaya hai) aur woh hamesha kaam karegi.
- Har role ko sirf usi ke kaam ki notifications: naya report → Admins, task assign → Worker, status change/resolved/rejected → Citizen, work submitted/task declined → Admins.
- Login par app notification permission maangti hai aur device ka FCM token aap ke apne profile (`users/{uid}.fcmToken`) mein save karti hai. Logout par token hata diya jata hai.
- **Koi secret/key code ya zip mein nahi hai.** Service-account key sirf `wrangler secret` se Cloudflare mein jayegi — use kabhi GitHub par commit ya kisi ko share na karein.

### Push activate karne ke steps (sab free)

1. Pehle upar wale **updated Firestore rules** Firebase Console mein publish karein.
2. Free Cloudflare account banayein: https://dash.cloudflare.com/sign-up
3. `notifications-worker/README.md` ke steps follow karein: wrangler install/login, `wrangler.toml` mein apna Firebase project ID, Firebase Console → Project settings → Service accounts se key bana kar `wrangler secret put FIREBASE_SERVICE_ACCOUNT_JSON` se secret set karein, phir `wrangler deploy`.
4. Deploy ke baad jo Worker URL mile (maslan `https://civic-pulse-notifications.<aapka-subdomain>.workers.dev`), use `lib/config/notification_config.dart` mein `notificationWorkerUrl` ki value bana dein.
5. App dobara build/install karein. Har role ke phone par ek dafa login karein taake FCM token save ho jaye, notification permission **Allow** karein.
6. Test: app poori band kar ke doosre role se action karein (maslan Citizen report banaye → Admin phone par push aani chahiye).
7. iOS par push ke liye Apple/APNs setup alag se chahiye hota hai; Android par upar wale steps kaafi hain.

## 3) Admin Statistics screen

- Purani placeholder "Analytics" screen ki jagah ab asli **Statistics** screen hai — Admin drawer aur dashboard dono se "Statistics" label se khulti hai.
- Real data se: total reports, pending review, verified, assigned, in progress, awaiting verification, resolved, rejected, **resolution rate % donut**, status/category/department breakdown bars, aur last 7/30 days ke reports.
- Ye screen `city_stats/overview` aggregate ko bhi sync rakhti hai taake Citizen city overview aur Worker department overview sahi rahen.

## Verification (v3)

- `flutter analyze`: **0 errors, 0 warnings** (sirf info-level notes).
- `flutter test`: **122/122 pass**, jin mein naye decline/submit transition, notification config aur 320dp/1.3x-text Statistics tests shamil hain.
- Cloudflare Worker: `node --check` pass, helper tests 4/4 pass.
- Firestore rules emulator par test **nahi** hue — deploy ke baad Decline aur Submit ek dafa khud test kar lein.

---

# v6 Update — Feedback fixes

## 1) Ek hi phone par saaray roles ki notifications
- Pehle logout par device ka FCM token delete ho jata tha, is liye ek phone par sirf aakhri login walay role ko push milti thi.
- Ab token logout par delete **nahi** hota. Admin, Citizen aur Worker — jis jis account se is phone par login karein ge, sab ki pushes isi phone par aayengi.
- **Test aise karein:** teeno roles se ek ek dafa login karein (har dafa notification permission **Allow**), phir Citizen se report banayein aur app band kar dein — Admin ki notification isi phone par aani chahiye. Isi tarah Admin task assign kare to Worker ki, aur status change par Citizen ki notification aayegi.
- Note: shared phone par purana account bhi is device par apni pushes pa sakta hai jab tak token rotate na ho ya app data clear na ho.

## 2) Dashboards ka theme Statistics jaisa
- Admin, Citizen aur Worker dashboards ke stat/overview cards ab wahi shared card use karte hain jo Admin Statistics screen par hai — teal/emerald theme, tinted circle mein icon. Neela/peela/laal multicolour khatam.

## 3) Admin filters horizontal chips + rejected reports delete
- All Incidents aur Work Progress ke filters ab vertical dropdowns ki jagah **horizontal chips** hain (All, Reported, Verified, Assigned, Accepted, In progress, Submitted, Resolved, Rejected), citizen reports walay style mein. Search aur Load more pehle jaisa hai.
- **Rejected report ab Firebase database se delete ho jati hai.** Sirf us ki **count** hamesha ke liye `city_stats/overview` ke `rejectedDeletedCount` mein rehti hai, is liye Statistics/City Overview ke total aur rejected count kam nahi hote.
- Purani rejected reports bhi Admin dashboard/Statistics/All Incidents/Work Progress khulte hi khud count ho kar delete ho jayengi (double-count nahi hoga).
- Citizen ko rejected report My Reports mein nazar nahi aayegi, lekin us ki notification milti rahegi.
- Worker ka **Decline** rejection nahi hai — woh report delete/count nahi hoti, Admin queue mein wapas jati hai.
- Rules change ki zaroorat **nahi**: admin ko report delete aur city_stats write pehle se allowed hai. Rules dobara publish karna lazmi nahi.
- ⚠️ Ek dafa `notifications-worker` folder mein `npx wrangler deploy` dobara chalayein, taake deleted rejected report ki push bhi Citizen ko jaye (worker code update hua hai).

## 4) Handled report dobara verify/reject nahi hogi
- Verify Completed Work, Verify/Reject Report aur Worker Submit screens ab **live status** dekhti hain. Kaam verify/send-back/submit ho jaye to buttons foran ghayab, aur wahi report dobara kholne par "already handled" nazar aata hai.

## 5) "priority does not exist" error fix
- Report parsing ab safe hai: jis report mein `priority` field na ho, wahan crash nahi hoga.

## 6) "local/demo" wording remove
- Screens par "local/locally/demo" walay jumlay hata diye gaye hain (maslan "Report local issues" → "Report civic issues"). Is ke ilawa functionality/UI change nahi hua.

---

# v12 Update — Worker Admin Approval Gate

- **Worker ab Admin ki approval ke baghair andar nahi ja sakta.** Naya Worker signup (email/password, Google ya Facebook) karay to usay **"Approval Pending"** screen par roka jata hai — dashboard aur tasks nahi khultay.
- Ye screen **live** hai: jaisay hi Admin **Worker Management** se approve karay ga, Worker khud-ba-khud apne dashboard par chala jayega, dobara login karne ki zaroorat nahi. Agar Admin reject kar day to wahi screen "Registration Not Approved" ka message dikhayegi.
- Pending screen par **Check Again** (dobara check) aur **Logout** buttons hain.
- Approve/reject honay par Worker ko app ke andar **notification** bhi milti hai.
- Purane (legacy) Worker accounts jin ke record mein approval fields hi nahi hain, woh phansein ge nahi — woh pehle ki tarah andar ja sakenge. Har naya signup approval fields lazmi likhta hai, is liye naya Worker hamesha approval tak ruka rahega.
- Citizen aur Admin par koi farq nahi para.
- ⚠️ **Ek dafa Firebase Console mein nayi `firestore.rules` publish karein** (Firestore Database → Rules → poori file paste → Publish). Ye v11 wali rules ke saath hi publish ho jayegi — alag se kuch nahi karna. Is se pending Worker approval se pehle tasks/reports nahi dekh sakay ga.
