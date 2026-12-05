<p align="center">
  <img src="assets/previews/readme-hero-ar.png" alt="Sammly KeySwitch hero banner">
</p>

<p align="center">
  <a href="https://sammly.com/"><img src="assets/icon-1024.png" width="110" alt="Sammly KeySwitch app icon"></a>
</p>

# Sammly KeySwitch · 1 | صمملي

خدمة مجانية ومفتوحة المصدر مقدمة من [Sammly Business Solutions | صمملي لحلول الأعمال التقنية](https://sammly.com) لتصحيح أخطاء لغة لوحة المفاتيح بين العربية والإنجليزية تلقائيًا بعد المسافة أو يدويًا عبر الاختصار، بدون ترجمة وبدون اتصال بالإنترنت أثناء العمل.

## التحميل (الإصدار `v1`)

حمّل حزم الإصدار الرسمي من صفحة [GitHub Release `v1`](https://github.com/SammlyCode/sammly-keyswitch/releases/tag/v1):

| المنصة | الحزمة | رابط التحميل المباشر | البصمة SHA-256 |
|---|---|---|---|
| **macOS** (Universal، غير موثّق سحابيًا) | صورة القرص `.dmg` | [`Sammly-KeySwitch-1-macOS-Universal.dmg`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg.sha256) |
| **Windows x64** (غير موقّع) | المثبت `.exe` | [`Sammly-KeySwitch-1-Windows-x64-Setup.exe`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe.sha256) |
| **Windows x64** (غير موقّع) | النسخة المحمولة `.zip` | [`Sammly-KeySwitch-1-Windows-x64-Portable.zip`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip.sha256) |
| **Windows ARM64** (غير موقّع) | المثبت `.exe` | [`Sammly-KeySwitch-1-Windows-arm64-Setup.exe`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe.sha256) |
| **Windows ARM64** (غير موقّع) | النسخة المحمولة `.zip` | [`Sammly-KeySwitch-1-Windows-arm64-Portable.zip`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip.sha256) |
| **الكود المصدري** | أرشيف المصدر `.zip` | [`Sammly-KeySwitch-1-Source.zip`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip.sha256) |

> **إفصاح مهم حول التوقيع والتشغيل:**
> - **macOS:** التطبيق موقّع بشهادة Developer ID (`GDPAL5493N`) مع Hardened Runtime، لكنه **غير موثّق سحابيًا لدى Apple (unnotarized)** لانتهاء العضوية. عند أول تشغيل بعد التحقق من SHA-256، إذا ظهرت رسالة Gatekeeper اضغط **Done** ثم افتح **إعدادات النظام ← الخصوصية والأمان ← Open Anyway**. تم التحقق الفعلي على Apple Silicon (`arm64`، macOS 27.0.1)؛ ولم يُختبر التشغيل الفعلي على معالجات Intel (`x86_64`).
> - **Windows:** المثبتات والحزم المحمولة **غير موقّعة رقميًا (unsigned Authenticode)**، لذا قد يعرض Windows SmartScreen تنبيه ناشر غير معروف — تحقق من بصمة SHA-256 قبل اختيار **More info ← Run anyway**. تم التحقق التفاعلي عبر UIA على Windows (`windows-2025` x64 بنتيجة **22 / 22** و`windows-11-arm` ARM64 بنتيجة **22 / 22**).

## الفكرة ببساطة

إذا كتبت والنظام على اللغة الخطأ، يصحح التطبيق الكلمات الشائعة تلقائيًا بعد المسافة على macOS وWindows، أو يحوّل أي نص محدد يدويًا عبر الاختصار (`Control + Option + L` على ماك أو `Ctrl + Alt + L` على ويندوز). التحويل يعتمد على مواضع المفاتيح وليس الترجمة.

| قبل التصحيح | بعد التصحيح |
|---|---|
| `lpl]` | محمد |
| `hgsghl ugd;l` | السلام عليكم |
| `اثممخ` | `hello` |

## الهوية وطريقة العمل

حرفا **w** و**ص** يشتركان في نفس المفتاح في توزيعات الكيبورد المدعومة؛ والسهمان المتعاكسان يعبّران عن التصحيح في الاتجاهين. شعار صمملي الأصلي محفوظ دون تعديل.

الصورة المعتمدة التالية تشرح الوضع اليدوي.

![طريقة الاستخدام](assets/previews/how-it-works.png)

## معاينة

الصور التالية رسوم توضيحية معتمدة للوضع اليدوي وليست لقطات من تطبيق تم اختباره فعليًا. أضيف إلى قائمة الماك خيار Auto Correct وحالة اكتشاف المسافة.

### macOS

![Sammly KeySwitch على macOS](assets/previews/macos-showcase.png)

### Windows

![Sammly KeySwitch على Windows](assets/previews/windows-showcase.png)

## طريقة الاستخدام

1. على الماك: بعد التحقق من بصمة SHA-256، افتح ملف DMG واسحب **Sammly KeySwitch.app** إلى `/Applications/` ثم افتحه من هناك. لأن حزمة DMG موقّعة بشهادة Developer ID بدون توثيق Apple السحابي (Notarization)، إذا ظهرت رسالة Gatekeeper في المرة الأولى اضغط **Done** ثم افتح **إعدادات النظام ← الخصوصية والأمان** وانزل لقسم الأمان واضغط **Open Anyway / الفتح على أي حال** بجانب التطبيق، ولا تعطّل Gatekeeper. في شاشة الترحيب الأولى وافق على بدء التشغيل إذا رغبت، ثم امنح صلاحية **Accessibility** ليبدأ المحرك بالعمل تلقائيًا دون إعادة تشغيل.
2. على ويندوز (`x64` و`ARM64`): بعد التحقق من بصمة SHA-256، شغّل المثبت للمستخدم الحالي (`Setup.exe`) أو الحزمة المحمولة (`Portable.zip`). الحزم **غير موقّعة رقميًا** وقد يظهر تنبيه SmartScreen المعتاد (يمكن اختيار **More info ← Run anyway**). يدعم التطبيق التصحيح التلقائي بعد المسافة والتصحيح اليدوي `Ctrl + Alt + L` وتبديل اللغة بين English US وArabic (101). تم التحقق التفاعلي على `windows-2025` x64 و`windows-11-arm` ARM64.
3. حدّد النص المكتوب باللغة الخاطئة.
4. اضغط `Control + Option + L` للماك أو `Ctrl + Alt + L` لويندوز.
5. راجع النص الناتج. إذا كانت لغة الكيبورد المستهدفة مثبتة، يمكن للتطبيق طلب تبديلها تلقائيًا.

من أيقونة شريط الماك أو جوار ساعة ويندوز يمكنك تشغيل وتعطيل الاختصار، تفعيل بدء التشغيل (اختياري)، زيارة صمملي، أو إنهاء البرنامج.

### التصحيح التلقائي على الماك

- بعد تثبيت التطبيق في `Applications` ومنح صلاحية **Accessibility**، اختر **Enable Auto Correct** من نافذة الإعداد الأولى أو فعّل **Auto Correct · تصحيح تلقائي** من شريط القوائم.
- أضف لوحتي **Arabic – PC** (`ArabicPC`) و**ABC/US** من إعدادات النظام > لوحة المفاتيح، واترك **Switch keyboard · تبديل اللغة** مفعّلًا لتبديل اللغة تلقائيًا بعد التحقق من استبدال النص.
- في المحررات الأصلية (TextEdit بالنص العادي والمنسّق، Notes، Mail، Pages، Stickies، Messages، Word) والمتصفحات (Chrome، Safari، Edge، Brave، Arc، Firefox — بما في ذلك حقول `<input>` و`<textarea>` و`contenteditable` ومحررات ProseMirror مثل ChatGPT): اكتب `hgsghl` بلوحة الإنجليزية ثم اضغط **Space**، ليُصحّح إلى «السلام » ويتحول الكيبورد إلى **Arabic – PC**. وبالعكس على **Arabic – PC**: اكتب `اثممخ` ثم Space ليُصحّح إلى `hello ` ويتحول الكيبورد إلى **ABC**.
- الكلمات العربية والإنجليزية الصحيحة، والروابط، والبريد، ومسارات الملفات، وأكواد البرمجة، وحقول كلمات المرور، وشريط عنوان المتصفح، ومفتاح `Enter` محمية ولا يتم تعديلها. يجمع محرك الكشف المحلي بين القاموس المدمج (`shared/auto-words.json`) وقوائم الحماية والمدقق اللغوي المحلي للنظام `NSSpellChecker` (`en` و`ar`) بدون أي اتصال بالإنترنت.
- **ويندوز:** يدعم الآن التصحيح التلقائي بعد المسافة، والوضع اليدوي (`Ctrl + Alt + L`)، وتبديل اللغة وتوافق المتصفح مع حماية كلمات المرور والحافظة. راجع [دليل الاختبار](docs/MANUAL-QA.md) و[تقرير التحقق](docs/VALIDATION.md).

## المميزات

- تحويل عربي ↔ English يدويًا وتلقائيًا بعد المسافة على macOS وWindows.
- أيقونة في شريط القوائم على macOS وSystem Tray على Windows.
- يعمل محليًا على الجهاز بدون سحابة أو تتبع.
- لا يعتمد على تسجيل حسابات أو اشتراكات.
- يدعم بدء التشغيل الاختياري.
- مرفق معه صور جاهزة لواجهة GitHub وREADME والنشر.

## الأنظمة والقيود

- **الماك:** macOS 13 أو أحدث (Intel وApple Silicon).
- **ويندوز:** Windows 11 (`x64` و`ARM64`).
- يدعم توزيع US QWERTY وArabic 101 / Arabic–PC؛ ليس كل توزيعات اللغة العربية.
- توافق المتصفح على الماك مفعّل افتراضيًا وقابل للإيقاف. في متصفح مدعوم، يستخدم الحافظة مؤقتًا للصق النص المحوّل ويستعيد محتواها السابق (بما في ذلك النصوص العادية وHTML وRTF المحفوظة حتى 2 ميجابايت في الوضع التلقائي)، ويتخطى العناصر المخفية أو المؤقتة أو الموعودة، دون الكتابة فوق أي نسخ متزامن.
- الإصدار الأول لا يضمن دعم كل المحررات والمتصفحات أو Adobe أو الطرفية. إذا لم يقدر على الوصول إلى نص قابل للتعديل بطريقة آمنة، يمتنع عن التحويل.
- التحويل يعتمد على مواضع المفاتيح، وقد لا يحفظ التنسيق أو علامات الترقيم الملتبسة؛ راجع النص واستخدم التراجع عند الحاجة.
- لا تستخدمه مع كلمات المرور أو مفاتيح API أو البيانات الحساسة.

## النشر على GitHub

أضفت سكربت جاهزًا للنشر:

```bash
bash scripts/publish-github.sh
```

السكربت يستهدف افتراضيًا المستودع `SammlyCode/sammly-keyswitch` كمستودع **عام Public**، ويجهّز git ثم يعمل commit وpush على الفرع `main`. ولا يستبدل مستودعًا موجودًا غير مرتبط بالمشروع أو يدفع بالقوة. استخدم `bash scripts/launch.sh` للبناء المحلي فقط، ثم اختبر وفق [قائمة الاختبار](docs/MANUAL-QA.md) قبل تنفيذ سكربت النشر منفصلًا. يبني GitHub Actions حزم الاختبار للنظامين، أما إصدار الحزم العامة فيتطلب التحقق والتوقيع.

## البناء والملفات الجاهزة

راجع [شرح البناء](docs/BUILD.md) و[الأمان والخصوصية](SECURITY.md) و[دليل النشر](docs/RELEASE.md).

الملفات الجاهزة المضافة داخل المشروع:

- `assets/previews/readme-hero.png`
- `assets/previews/github-social-preview.png`
- `assets/previews/macos-showcase.png`
- `assets/previews/windows-showcase.png`
- `assets/icon-1024.png`

## خدمة مجانية من صمملي لحلول الأعمال التقنية

Sammly KeySwitch خدمة مجتمعية مجانية ومفتوحة المصدر تقدمها [Sammly Business Solutions | صمملي لحلول الأعمال التقنية](https://sammly.com) لتسهيل الكتابة اليومية بالعربية والإنجليزية، بأداة خفيفة تعمل محليًا بنسبة 100% دون جمع بيانات أو تسجيل ضغطات المفاتيح أو اتصال سحابي. الكود متاح برخصة MIT، مع استثناء شعار صمملي وعلامتها التجارية والملفات البصرية في `assets/`. نرحب بالمقترحات والمساهمات البرمجية عبر GitHub.

[Validation status](docs/VALIDATION.md) · [Release Notes](docs/RELEASE-NOTES.md) · [Quick start](START-HERE.txt)
