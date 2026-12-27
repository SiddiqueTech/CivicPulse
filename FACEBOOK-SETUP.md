# Facebook Login Setup — CivicPulse (Roman Urdu Guide)

Assalam-o-Alaikum Muhammad! App ke andar Facebook login ka saara code tayyar hai,
aur tumhari asli **App ID** aur **Client Token** app ki file
(`android/app/src/main/res/values/strings.xml`) mein **daal diye gaye hain** —
woh wala step ho gaya, tumhein file mein kuch paste nahi karna.

**Ab sirf ye 3 kaam baqi hain:**
1. **Meta app mein Android platform** add karo: package name
   `com.example.civic_pulse`, class name `com.example.civic_pulse.MainActivity`,
   aur apne computer se nikala hua **key hash** (neeche Step 2 mein tareeqa hai).
2. **Firebase Console** → Authentication → Sign-in method → **Facebook** ON
   karo, wahan apni **App ID** aur **App Secret** dalo. Firebase tumhein ek
   **OAuth redirect URI** dega — woh copy kar ke Meta app mein
   Facebook Login → Settings → **Valid OAuth Redirect URIs** mein paste karo
   aur Save karo.
3. App **dobara build** kar ke phone par Facebook login test karo.

Neeche poori tafseel step by step hai, araam se karo.

> **Zaroori:** App Secret aur Client Token kabhi chat mein, GitHub par, ya kisi ko
> mat bhejna. Ye sirf tumhare paas rahenge. App ID secret nahi hoti.

Tumhari app ki maloomat (yehi har jagah use hongi):
- **Package name:** `com.example.civic_pulse`
- **Firebase project:** `civicpulse-6b316`

---

## Step 1 — Meta par app banao

1. Browser mein https://developers.facebook.com/apps/ kholo aur apne Facebook
   account se login karo.
2. **Create App** par click karo → app ka naam **CivicPulse** likho → Create.
3. App ban jaye to dashboard par **Add Product** (ya left menu mein Products)
   mein se **Facebook Login** ke samne **Set Up** par click karo.
4. Platform poochay to **Android** select karo.
5. **Package name** mein ye likho: `com.example.civic_pulse`
6. **Class name** mein ye likho: `com.example.civic_pulse.MainActivity`
7. **Key hash** manga jayega. Ye tumhare computer se niklega (Step 2).
8. Left menu: **App Settings → Basic**. Yahan tumhein milega:
   - **App ID** (numbers wali) — ye Step 4 mein app ki file mein dalegi
   - **App Secret** (Show par click karne se dikhega) — ye Step 3 mein Firebase mein dalega
   - **Client Token**: isi Basic page par neeche hota hai, ya
     **App Settings → Advanced → Security** mein. Ye Step 4 mein dalega.

## Step 2 — Key hash nikalo (Windows par)

1. Apne computer par Command Prompt (cmd) kholo.
2. Ye command chalao (debug key ke liye; password poochay to `android` likho):

   ```
   keytool -exportcert -alias androiddebugkey -keystore "%USERPROFILE%\.android\debug.keystore" | openssl sha1 -binary | openssl base64
   ```

   - Agar `keytool` na mile to Android Studio ke folder mein hota hai, masalan:
     `C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe`
   - Agar `openssl` na mile to ye asaan tareeqa hai: project folder mein
     `android` folder ke andar ja kar chalao:
     `gradlew signingReport` — output mein **SHA1** milega. Us SHA1 ko
     https://developers.facebook.com/docs/android/getting-started par diye
     tareeqay se base64 mein badalna hoga, ya Meta dashboard mein jo
     "key hash" ka box hai wahan aksar SHA1 bhi chal jata hai jab app
     development mode mein ho. Sab se asaan pehla wala command hai.
3. Jo lambi si value (masalan `abc123...=`) mile, woh Step 1 wale
   **Key hash** box mein paste kar ke Save karo.

> Note: Jab tum final/release APK banaoge to us ki key alag hogi, us ka key
> hash bhi yahan add karna hoga. Abhi testing ke liye debug wala kaafi hai.

## Step 3 — Firebase mein Facebook login ON karo

1. https://console.firebase.google.com kholo → apna project **civicpulse-6b316** select karo.
2. Left menu: **Build → Authentication → Sign-in method** tab.
3. **Facebook** par click karo → **Enable** ON karo.
4. **App ID** aur **App Secret** Step 1 wale paste karo → **Save**.
5. Save karne ke baad wahi screen par ek **OAuth redirect URI** dikhega,
   kuch is tarah: `https://civicpulse-6b316.firebaseapp.com/__/auth/handler`
   Isay copy karo.
6. Wapas Meta dashboard: **Facebook Login → Settings** mein
   **Valid OAuth Redirect URIs** wale box mein woh URI paste karo → Save.

## Step 4 — App ki file mein App ID + Client Token (HO GAYA ✅)

Ye step tumhein nahi karna — tumhari asli App ID aur Client Token
`android/app/src/main/res/values/strings.xml` mein pehle se daal diye
gaye hain. File mein kuch change mat karna.

## Step 5 — Test karo, phir app Live karo

1. App dobara build/install karo aur Facebook button se login try karo.
2. Shuru mein Meta app **Development mode** mein hoti hai — is mode mein sirf
   tum (app admin) aur woh log login kar sakte hain jinhein tum
   **App Roles → Roles** mein Tester add karo. Apne test ke liye ye kaafi hai.
3. Jab sab logon ke liye kholna ho to Meta dashboard ke upar wale switch se
   app ko **Live** karna hoga. Live karne ke liye Meta **Privacy Policy URL**
   mangta hai (App Settings → Basic mein). Ek simple privacy policy page
   bana kar us ka link wahan dalna hoga — jab ye stage aye to mujhe bata
   dena, main page ka text bana dunga.
4. `email` aur `public_profile` permissions standard hain, in ke liye alag
   se Meta review nahi chahiye hota.

## Login ke baad kya hoga (app ke andar)

- **Pehli dafa** Facebook se aane wala user "Complete Profile" screen par
  jayega (naam/email Facebook se bhara hua ayega), role select karega
  (Citizen/Worker) — bilkul Google login ki tarah. Profile Firestore mein
  ban jayegi.
- **Agli dafa** wohi banda seedha apne dashboard par jayega, role waisa hi
  rahega.
- Agar kisi ka email pehle se email/password ya Google se bana hua hai to
  app saaf message degi ke wohi purana tareeqa use karo.
- Logout karne par Facebook session bhi logout ho jata hai.

## Agar phir bhi na chale to check karo

- strings.xml mein teeno values sahi paste hui hain? Teesri line `fb` + App ID hai?
- Firebase mein Facebook **Enable** hai aur App Secret sahi dala hai?
- Meta mein package name `com.example.civic_pulse` aur key hash sahi hai?
- OAuth redirect URI Meta mein paste kiya tha?
- Jo error message screen par aye, woh mujhe bhej do (secret values mat bhejna).
