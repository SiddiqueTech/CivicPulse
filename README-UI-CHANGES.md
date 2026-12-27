# CivicPulse — UI Update (Fresh Civic Design)

## v21 — Asal Departments system + Rejected Worker dobara apply kar sakta hai

### 1) Departments ab asal hain (fake nahi)
- Departments ab Firebase ke `departments` collection mein save hote hain. Pehli dafa Admin **Departments** screen kholega to 6 built-in departments khud save ho jayenge: Water, Electricity, Sanitation, Roads & Infrastructure, Gas, Public Safety. Ye sirf **ek dafa** hota hai — dobara screen kholne se duplicate nahi banenge, aur jo department Admin delete kar de woh wapas nahi ayega.
- Admin Departments screen par **Add** karne se naya department asal mein save hoga, **Edit** se naam/description badal sakte ho, **Delete** bhi asal hai — lekin hifazat ke saath:
  - Jis department mein koi **Worker** hai, woh delete nahi hoga (wajah screen par likhi ayegi).
  - Jis department ki koi **open report** (Resolved/Rejected ke ilawa) hai, woh bhi delete nahi hoga.
  - Jin departments par citizen categories ki reports jati hain (Water, Electricity, Gas, Sanitation, Roads & Infrastructure), woh delete nahi honge — har department ke neechay likha hoga ke kin categories ki reports wahan jati hain. Public Safety ya tumhara add kiya hua naya department, agar koi worker/open report na ho, delete ho sakta hai.
- Naya department add karte hi woh **Worker signup** (email + Google/Facebook complete profile), **Assign Incident** ki department list, **Worker Management filter** aur **Work Progress filter** mein khud nazar ayega. Agar collection khaali ho ya internet na ho to signup puranay 6 built-in departments dikha kar phir bhi chalega — signup kabhi rukega nahi.
- Citizen ki 9 report categories wohi hain. Har category sahi department mein jati hai (Road Maintenance → Roads & Infrastructure, Street Lights → Electricity, Public Property → Roads & Infrastructure, Drainage → Water). Purana masla bhi theek hai: worker ka department "Water" aur report ka "water/Water Supply" alag samjha jata tha, is liye Water worker assign list mein miss ho sakta tha — ab sab naam ek hi department samjhe jate hain. Statistics mein bhi department ke puranay naam ek hi count mein jud jayenge.
- Assign screen par Admin chahe to report ka department badal kar doosray department ke worker ko bhi assign kar sakta hai.

### 2) Rejected Worker dobara apply kar sakta hai
- Jis Worker ko Admin reject kar de, us ka account delete **nahi** hota tha aur wohi email se naya account bhi nahi ban sakta tha — email phans jati thi. Ab "Registration Not Approved" screen par **Apply Again** ka form hai: naam, phone aur department (live list se) theek kar ke dobara bhej sakta hai.
- Apply Again dabane se wohi account dobara **Pending** ho jayega, Admin ko nayi registration wali **push notification dobara jayegi**, aur woh Admin ki Pending list mein nazar ayega. Admin approve kare to dashboard khul jayega.
- Worker khud ko approve nahi kar sakta, role/email nahi badal sakta — ye Firebase rules mein band hai. Apply Again sirf Rejected halat mein chalta hai, bar bar spam nahi ho sakta. Admin chahe to rejected worker ko waisay hi direct approve bhi kar sakta hai jese pehle karta tha.

**Lazmi steps (is dafa teeno):**
1. **Firestore rules publish karo:** Firebase Console → Firestore Database → Rules → is project ki `firestore.rules` file ka saara text paste kar ke **Publish**. (Departments ki list signup par login se pehle parhne aur Apply Again ke liye ye lazmi hai. Department ke naam/description public parhay ja sakte hain, in mein koi personal data nahi hota; add/edit/delete sirf Admin kar sakta hai.)
2. **Notification Worker redeploy karo:** project folder mein `cd notifications-worker` phir `npx wrangler deploy`. (Statistics ke department naam theek ginne ke liye; Apply Again ki push wohi purana worker-registration event use karti hai.)
3. App build/install karo. Phir **Admin login kar ke ek dafa Departments screen kholo** — 6 departments save ho jayenge aur list mein nazar ayenge.

Test: Departments screen par naya department add karo (masalan "Parks & Gardens") → naya Worker signup kholo, dropdown mein woh nazar ana chahiye → Assign screen aur filters mein bhi. Kisi department ko delete kar ke dekho jis mein worker hai — wajah ke saath rukna chahiye. Phir ek Worker reject karo, usi account se login kar ke **Apply Again** dabao → Admin ko push ani chahiye aur Pending list mein woh worker dobara nazar ana chahiye → approve karo, worker ka dashboard khulna chahiye.

## v20 — Saaray missing notification scenarios lag gaye

Ab har scenario mein sahi bande ko notification jayegi. **Push** matlab band app par phone par anay wali, **In-app** matlab bell wali list mein record.

| Kya hua | Push kis ko | In-app kis ko |
|---------|-------------|---------------|
| Citizen report submit kare | Admin | Admin + Citizen ko confirmation record |
| Critical Zone ban jaye | Admin | Admin |
| Admin report Verify kare | Citizen | Citizen |
| Admin worker Assign kare | Worker + **Citizen** | Worker + Citizen |
| Worker Accept kare | Citizen + **Admin** | Citizen + Admin |
| Worker Start kare (In progress) | Citizen + **Admin** | Citizen + Admin |
| Worker kaam Submit kare | Admin | Admin |
| Admin kaam approve kare (Resolved) | Citizen + **Worker** | Citizen + Worker |
| Admin report Reject kare | Citizen (wajah समेत) | Citizen |
| Worker task Decline kare | Admin | Admin |
| Admin kaam **wapas bheje** (send back) | **Worker** + Citizen status | Worker + Citizen |
| **Naya Worker register ho** (email/Google/Facebook) | **Admin** | Admin |
| Admin Worker ko **Approve** kare | **Worker** | Worker |
| Admin Worker ko **Reject** kare | **Worker** | Worker |

Bold walay v20 mein naye hain. Kuch khaas baatein:
- Naya Worker register ho to Admin ko foran push ayegi "New worker registration — approval pending", naam aur department समेत. Har registration sirf **ek dafa** announce hogi, signup retry se dobara nahi.
- Worker approve/reject par ab push bhi jayegi, sirf in-app nahi — worker app band kar ke betha ho tab bhi pata chal jayega.
- Citizen ko apni report submit hone ka in-app confirmation record bhi milega (push nahi, screen par success pehle hi ata hai).
- Khud ko apni hi push nahi jati. Ek hi phone par Admin/Citizen/Worker teeno login hon to teeno ki notifications usi phone par ayengi, jese pehle ata tha.
- Jo Worker v20 se pehle register ho chuke hain aur pending hain, un ki registration notification dobara nahi jayegi — woh Pending list mein pehle se nazar aa rahe hain. Naye registrations par ayegi.

**Lazmi steps:**
1. **Notification Worker redeploy karo:** project folder mein `cd notifications-worker` phir `npx wrangler deploy`.
2. App build/install karo.
3. **Rules publish karne ki zaroorat nahi hai.**

Test: naya Worker account banao → Admin ke phone par push ani chahiye. Admin approve kare → Worker ko push. Report assign karo → Citizen ko bhi push. Worker Accept/Start kare → Admin ko bhi push. Kaam submit kar ke Admin wapas bheje → Worker ko push. Resolve karo → Worker ko "Work approved" push.

## v19 — Citizen header card + In Progress count theek

1. **Citizen dashboard header** ab wohi neela gradient card hai jo pehle "Report an Issue" banner ka tha — pic safed gol circle mein, "Good day, naam" safed text mein. **"Report an Issue" banner hata diya hai** kyun ke neechay floating **+ Report Issue** button har tab par hai aur side menu mein bhi tile hai.
2. Signup / Complete Profile par photo ke neechay se **"(optional)" lafz hata diya** — ab sirf "Add profile photo" / "Add your own photo" likha ayega. Photo pehle bhi lazmi nahi thi, ab bhi nahi hai; baghair photo account ban jayega.
3. **In Progress ka matlab har jagah ek:** sirf woh report gini jayegi jis par Worker ne **Start** dabaya ho. Assign ya Accept par count nahi barhega. Citizen ke "My Reports" cards mein **In Progress card** (aur saath Resolved card) add ho gaya hai — ye tumhari apni reports ka live count hai. City Overview ka In Progress bhi ab sirf Start wali reports ginta hai, aur notification server har report event (nayi report, assign, start, submit, resolve) par City Overview ke numbers khud fresh kar dega — Admin ke dashboard kholne ka intezar nahi karna parega. Admin dashboard aur Statistics pehle hi Start-only gin rahe thay, wahan koi tabdeeli nahi.

**Lazmi steps:**
1. **Notification Worker redeploy karo** (City Overview fresh rakhne ke liye): project folder mein `cd notifications-worker` phir `npx wrangler deploy`.
2. App build/install karo, Citizen login kar ke header, cards aur City Overview check karo.
3. Rules publish karne ki zaroorat **nahi** hai.

Test: Citizen report → Admin assign → Worker Accept — In Progress phir bhi 0 rehna chahiye. Worker **Start** dabaye to Citizen card aur City Overview dono mein 1 ho jana chahiye.

## v18 — Incident History mein Resolved reports nazar ayengi

Citizen Profile → Incident history khaali nazar ati thi, halanke report resolve ho chuki thi. Wajah ye thi ke woh screen purani demo list parh rahi thi, asal Firestore reports nahi. Ab Incident History tumhari apni asal reports live parhti hai aur jin ka status **Resolved** hai woh wahan nazar ayengi. My Reports pehle hi asal data parh rahi thi.

Is version ke liye **koi rules publish ya worker deploy nahi karna** — sirf app build/install karo, Citizen login kar ke Profile → Incident history check karo; resolve ki hui report wahan honi chahiye.

Assalam-o-Alaikum Muhammad! Ye sirf **UI/design update** hai. App ki functionality bilkul waisi hi hai jaisi pehle thi.

## v14 — Filters saaf design + Verify ke baad Assign

**1. All Incidents aur Work Progress ke filters naye design mein:**
- Pehle 4-5 chip rows ek ke neeche ek thay, screen bhari bhari lagti thi. Ab sirf **search bar + ek status wali row + Filters button** nazar ata hai.
- **Filters button** dabane se neeche se ek saaf panel (bottom sheet) khulta hai jahan Category / Priority / Sort (All Incidents) ya Worker / Department / Category (Work Progress) select kar ke **Apply filters** dabao. **Clear all** se sab reset.
- Jo filter lagaya ho, Filters button par us ki **ginti (badge)** ati hai aur neeche chhoti chips mein nazar ata hai — chip ke cross se ek filter hata sakte ho.
- Saari purani filter functionality waisi hi hai: search, status, counts, Load more, rejected count — kuch kam nahi hua.

**2. Admin verify kare to wahin Assign ka option:**
- Report **Verify** karte hi seedha **Assign Worker** screen khul jati hai — worker select kar ke assign karo to khud **Admin dashboard** par aa jao ge.
- Agar abhi assign nahi karna to **Assign Later** dabao, dashboard par wapas, report Verified rehti hai baad mein assign karne ke liye.
- Agar us department ka koi approved worker available nahi hai to saaf message ayega aur **Back to Dashboard** button se wapas — admin kahin phansega nahi.
- Reject karne par pehle ki tarah seedha dashboard.

Is version ke liye **koi rules publish ya deploy nahi karna** — sirf build kar ke test karo:
1. Admin → All Incidents aur Work Progress: Filters button, panel, Apply/Clear, badge check karo.
2. Ek nayi report verify karo → Assign screen ani chahiye → assign kar ke dashboard check karo.
3. Ek report verify kar ke Assign Later bhi try karo.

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

---

# v13 Update — Theme 4 (Royal Blue) + Testing Fixes

## 1) Naya professional theme (Theme 4)
- Poori app ka rang ab **Royal Blue + White** hai (sky-blue accents), teal/emerald khatam. Citizen, Admin, Worker — teeno roles, saari screens (splash, welcome, onboarding, login/signup, dashboards, drawers, statistics, filters, buttons, bottom navigation).
- Light mode: safed cards, royal blue buttons/selected chips, soft-blue circle mein stat icons, status chips (Pending blue, In Progress amber, Resolved green, Rejected red).
- Dark mode: deep navy version usi blue family ka.
- Welcome screen ki tasveer par halka blue tint laga diya hai taake naye theme se match kare.

## 2) Faltu instruction lines remove
- Dashboards par profile picture/naam ke neeche wali lines, welcome cards ki helper lines, profile screens ki role/description lines, report flow ki helper lines, admin/worker info boxes ("What verification means", "Task Lifecycle" waghera) aur login/signup/settings ki subtitle lines hata di gayi hain.
- Zaroori cheezein (field labels/hints, errors, empty-state guidance) waisi hi hain.

## 3) Action ke baad khud dashboard
- **Citizen** report submit karay to seedha Citizen dashboard par aayega — "View My Reports / View Report" walay buttons khatam, sirf success message nazar aayega.
- **Admin** worker assign / report verify-reject / completed work approve-sendback / department add-delete karay to khud Admin dashboard par wapas.
- **Worker** task accept-decline / status update / work submit karay to khud Worker dashboard par wapas.
- Back button dabane se purani bhari hui form par wapas nahi jaya ja sakta.
- Sirf Worker Management (approve/reject) aur Duplicate Review list par rehte hain, kyunke wahan ek ke baad ek kai items handle karne hote hain.

## 4) 🔴 Notification na aanay ki asal wajah mil gayi — Worker REDEPLOY lazmi hai
- Wajah phone ya settings nahi thi: Cloudflare Worker mein Firebase project ID ki jagah placeholder deploy ho gaya tha, is liye **har push server par fail ho raha tha** aur app ko pata bhi nahi chalta tha. Ab theek kar diya hai: app ab server ka jawab check karti hai, fail ho to dobara koshish karti hai, aur Admin ke liye app ke andar wali notification bhi server khud banata hai.
- ⚠️ **Lazmi step:** computer par project folder mein `cd notifications-worker` phir `npx wrangler deploy` chalayein.
- Phir browser mein kholein: `https://civic-pulse-notifications.siddique786.workers.dev/health` — dono `true` honay chahiye: `"projectConfigured":true` aur `"serviceAccountConfigured":true`. Agar doosra `false` aye to `npx wrangler secret put FIREBASE_SERVICE_ACCOUNT_JSON` chala kar Firebase service-account JSON paste karein (ye JSON kisi ko bhejna nahi, GitHub par bhi nahi), phir dobara `npx wrangler deploy`.
- Is fix ke liye Firestore rules publish karne ki zaroorat nahi (v12 wali rules apni jagah alag se pending hain — wo ek dafa publish karni hi hain).

## 5) Notification test aise karein
1. v13 build/install karein: `flutter pub get` phir `flutter build apk --debug` (APK `build/app/outputs/flutter-apk/app-debug.apk` mein banti hai).
2. Apne phone par **Admin account se ek dafa login** karein aur notification permission **Allow** karein (agar pehle deny ki thi: Settings → Apps → CivicPulse → Notifications → Allow; "CivicPulse Alerts" channel bhi on rakhein).
3. Battery: Settings → Apps → CivicPulse → Battery → **Unrestricted** (Xiaomi/Realme/Infinix par autostart bhi Allow karein agar option hai).
4. App poori band kar dein (recent apps se swipe kar ke).
5. Dost ke phone se Citizen report submit karwayein — aap ke phone par **"New civic report"** push aana chahiye, app band honay ke bawajood. App khol kar notifications mein bhi entry hogi.
6. Agar push na aye to pehle `/health` wala page check karein, phir bata dein — server logs se exact wajah pata chal jayegi.

## Verification (v13)
- `flutter analyze`: **0 errors, 0 warnings** (sirf info-level notes).
- `flutter test`: **150/150 pass**, jin mein naye Theme 4 colour tests, auto-dashboard navigation test aur 320dp/1.3x-text overflow tests shamil hain.
- Cloudflare Worker tests: **7/7 pass**.
- ⚠️ Asal closed-app push yahan se test nahi ho sakta — wo redeploy + phone test se hi confirm hoga.

---

# v15 Update — AI Smart Critical Detection (Phase 1)

## Ye system kya karta hai
- Jab bhi koi Citizen nayi report submit karta hai, system khud check karta hai ke **pichle 2 ghante mein 500 meter ke andar** kitni reports ayi hain.
- Har cluster ko **0–100 risk score** milta hai: kitni reports (35), category kitni khatarnak hai (25 — Electricity/Public Safety sab se zyada, Water/Drainage zyada, Garbage kam), kitne alag citizens ne report ki (20), kitni tezi se barh rahi hain (10), aur ek hi masla bar bar aa raha hai ya nahi (10 — maslan 5 Water reports = pipe phata hua).
- **Critical** tab hota hai jab: 4+ reports aur score 55+, ya 3+ khatarnak category (Electricity/Gas) reports score 60+ ke saath, ya score akela 75+.
- Critical honay par Admin ko **foran push notification** ("🚨 Critical Zone detected") aur app ke andar notification milti hai, wajah ke saath: maslan *"5 Water Supply reports within 400 m in 90 min, reported by 4 citizens"*.
- Ek hi area ki bar bar reports par notification spam nahi hota: wahi alert update hota hai, dobara push sirf tab jab reports 2 aur barh jayein ya score 15+ barh jaye.
- Admin dashboard par laal **Critical Zone** card nazar aata hai (sirf jab koi active alert ho). Us par tap karne se **Critical Alerts** screen khulti hai: risk score, wajah, map par laal zone, us area ki saari reports, aur **suggested worker** (matching department ka approved worker jis ke paas sab se kam kaam ho).
- System sirf **suggest** karta hai, assign hamesha Admin khud karta hai. Alert ko **Acknowledge** ya **Mark resolved** bhi kar sakte hain.
- Citizen aur Worker ko ye alerts nazar nahi aate — sirf Admin ko.
- Ye Phase 1 hai: explainable scoring engine. Jab reports ka data zyada ho jayega to isi par asal ML model train ho sakta hai (Phase 2).

## ⚠️ Lazmi steps (ek dafa)
1. **Firestore rules publish karein:** v15 zip ki `firestore.rules` ka poora text Firebase Console → Firestore Database → Rules mein paste kar ke **Publish** (nayi `critical_alerts` collection ke liye zaroori hai).
2. **Notification Worker redeploy karein:** computer par project folder mein `cd notifications-worker` phir `npx wrangler deploy` (detection isi Worker mein chalti hai).
3. App build/install karein: `flutter pub get` phir `flutter build apk --release`.

## Test aise karein
1. Admin account se login kar ke notification **Allow** karein, phir app band kar dein.
2. 4 alag Citizen accounts (ya doston) se **ek hi area** (map par qareeb qareeb pin) se **Water Supply** ki reports submit karwayein, thodi thodi dair mein.
3. Chauthi report par Admin ke phone par **"🚨 Critical Zone detected"** push aana chahiye.
4. App khol kar Admin dashboard par laal Critical Zone card dekhein, tap kar ke map, wajah, suggested worker aur reports check karein.
5. Note: ek hi Citizen ki 4 reports se Critical nahi hoga (system alag citizens ginata hai taake spam se jhoota alarm na bajay), aur map par pin lagana zaroori hai — bina location wali report cluster mein nahi aati.

---

# v16 Update — Profile Pictures + Notification Diagnosis

## 1) Profile pictures (har role ke liye sahi photo)
- **Admin:** aap ki apni photo app ke andar laga di hai (`assets/images/admin_profile.jpg`, 512x512, ~29 KB). Admin dashboard, drawer aur Admin Profile par yehi photo nazar aayegi — jab tak aap khud koi aur photo upload na karein. Upload ki hui photo hamesha is par jeetegi; uploaded photo remove karein to wapas yehi photo aa jayegi.
- **Citizen / Worker:** ab in ko Admin wali photo **kabhi nazar nahi aayegi**. Photo na ho to naam ke **initials** (maslan "Ali Raza" = AR) rang-daar circle mein nazar aayenge.
- **Photo ab save hoti hai:** pehle photo sirf app band honay tak rehti thi. Ab Citizen, Worker aur Admin — teeno ki photo Firestore mein un ke apne profile par save hoti hai (compressed, zyada se zyada 150 KB; is se bari photo par saaf message aayega ke chhoti photo choose karein). App dobara kholne / doosray phone par login karne se bhi photo wahi rahegi.
- **Signup par photo:** email signup par "Add profile photo (optional)" se gallery/camera se photo laga sakte hain. Google/Facebook se pehli dafa aane walay ki provider wali photo khud lag jayegi, aur chahein to apni photo bhi laga sakte hain (apni photo jeetegi).
- **Baad mein change/remove:** Citizen "Edit Profile" mein, Worker aur Admin apni profile screen par photo par tap kar ke gallery/camera/remove — sab Firestore mein save hota hai. Edit Profile ke naam/email/phone bhi ab asal mein save hotay hain (pehle sirf screen par badaltay thay).

## 2) Notification na aanay ki diagnosis (asal wajah ab screen par nazar aayegi)
Aap ne confirm kiya: permission **Allowed** thi, app force-stop **nahi** ki, aur v14 install ke baad Admin se **dobara login bhi kiya tha** — yani token-on-login chal chuka tha. Is liye masla in mein se kisi jagah hai: (a) token Admin ke profile par save hi nahi hua, (b) Worker ko authorized Admin recipient nahi mila (role ki spelling / `adminAuthorized`), (c) dost ki app purani version par thi jis se push call gaya hi nahi, ya (d) purana/stale token. v16 in sab ko **visible** kar deta hai aur do asal kamzoriyan fix bhi karta hai:
- **Fix 1:** pehle token save fail ho jaye to bhi app samajh leti thi ke register ho gaya, aur 5-minute throttle dobara koshish rok deta tha. Ab save fail ho to retry hota hai — login par, profile load honay par, Admin dashboard khulne par aur app resume par saved token current token se compare ho kar missing/stale ho to khud repair ho jata hai.
- **Fix 2:** Worker pehle FCM ke `INVALID_ARGUMENT` error par bhi token delete kar deta tha — ye error payload ki wajah se bhi aa sakta hai, yani achha token har dafa ur sakta tha. Ab token sirf tab delete hota hai jab FCM pakka kahe ke token mar chuka hai (`UNREGISTERED`).
- **Naya "Notifications" card** (Admin Profile aur Settings, sirf Admin ko): Permission Allowed/Not allowed, **Token registered: Yes/No + last updated**, aur stored **role / admin authorized** ki asal values.
- **"Test notification" button:** server sirf aap ke apne phone par test push bhejta hai (koi aur recipient choose nahi ho sakta; ye sirf push hai, app ke andar notification nahi banti). Result mein server ke counts nazar aayenge: **recipients / sent / failed** aur ye bhi ke nayi report ki push **kitne admins ko jayegi aur un mein se kitno ka token saved hai**.

## ⚠️ Lazmi steps (ek dafa)
1. **Firestore rules publish karein:** v16 zip ki `firestore.rules` ka poora text Firebase Console → Firestore Database → Rules mein paste kar ke **Publish** (profile photo ki size limit ke liye; agar v15 wali rules abhi tak publish nahi keen to ye wohi publish kar degi).
2. **Notification Worker redeploy karein:** computer par project folder mein `cd notifications-worker` phir `npx wrangler deploy` (Test button aur counts isi update se aayenge).
3. App build/install karein: `flutter pub get` phir `flutter build apk --debug` (APK `build/app/outputs/flutter-apk/app-debug.apk` mein banti hai).

## Notification test aise karein
1. v16 install kar ke **sab se pehle Admin account se login** karein, permission **Allow** karein (taake is version mein token register ho jaye).
2. **Admin Profile** (ya Settings) mein **Notifications** card dekhein: Permission **Allowed**, Token registered **Yes**, last updated aaj ki date/time, role **Admin / Yes** hona chahiye. Agar Token **No** hai to yehi asal wajah thi — "Test notification" dabayein, ye token refresh kar ke dobara check karega.
3. **Test notification** dabayein: phone par "Civic Pulse test notification" aana chahiye aur result mein **sent: 1** aur "New-report push would go to 1 admin(s), 1 with a saved token" nazar aana chahiye.
   - Agar **sent: 0 / no_token_registered** aye: token save nahi ho raha — rules publish wala step check karein.
   - Agar **admins 0** aye: Firestore mein Admin document ka `role` bilkul `Admin` aur `adminAuthorized` boolean `true` check karein.
   - Agar test aa jaye lekin dost ki report par na aye: masla dost ki taraf hai — dost ko bhi yehi (ya kam az kam v13+) version install karwayein aur report submit ke baad success message aanay tak app band na karein.
4. Battery: Settings → Apps → CivicPulse → Battery → **Unrestricted**.
5. App band kar dein (recent apps se swipe; **force-stop nahi**), phir dost ke phone se Citizen report submit karwayein — "New civic report" push aana chahiye.

## Verification (v16)
- `flutter analyze`: **0 errors, 0 warnings** (sirf info-level notes).
- `flutter test`: **183/183 pass**, jin mein naye avatar fallback (Admin-only photo), photo size cap, token-registration decision, diagnostics card aur 320dp/1.3x-text tests shamil hain.
- Cloudflare Worker tests: **16/16 pass**, jin mein self-only test event aur diagnostic counts shamil hain.
- ⚠️ Asal closed-app push yahan se test nahi ho sakta — wo redeploy + upar walay phone test se hi confirm hoga; is dafa card ke counts exact wajah bata dein ge.

## v17 — Notification HTTP 500 fix + diagnostics

Test notification par "Server error (HTTP 500)" a raha tha. Worker ab:
- Service-account secret ki private key mein literal `\n` (escaped newlines) ho to khud theek kar leta hai — ye paste ki aam ghalti hai aur pehle har notification chup chaap 500 par mar jati thi.
- Koi bhi failure bare 500 nahi hoga: jawab mein stage (config/oauth/firestore/auth) + reason ayega, jo Admin Notifications card par nazar ayega.

**Lazmi steps:**
1. `cd notifications-worker` phir `npx wrangler deploy`
2. App rebuild/install (card ab stage/reason dikhata hai)
3. Admin login → Notifications card → Test notification
4. Agar phir fail ho to card par likha stage/reason note karo, aur computer par `npx wrangler tail` chala kar dobara test karo — log mein `notify failed stage=... reason=...` wali line ayegi. Woh line (secret/token us mein nahi hota) Muse ko bhej do.
   - stage=config: secret dobara lagao — `npx wrangler secret put FIREBASE_SERVICE_ACCOUNT_JSON`, poori JSON file ka text paste karo, phir deploy.
   - stage=oauth (invalid_grant): service-account key purani/revoke ho sakti hai — Firebase Console se nayi key bana kar secret dobara lagao.
   - stage=firestore: project id / service account permissions check karo.
