<p align="center" dir="rtl"><strong>العربية</strong> · <a href="README.en.md" lang="en">Read in English</a></p>

<p align="center"><a href="https://sammly.com"><img src="assets/brand/sammly-wordmark-original.webp" width="320" alt="Sammly Business Solutions | صمملي لحلول الأعمال التقنية"></a></p>
<p align="center"><a href="https://sammly.com"><img src="assets/icon-1024.png" width="100" alt="Sammly KeySwitch app icon"></a></p>

<h1 align="center">Sammly KeySwitch · 1</h1>
<p align="center"><strong>تصحيح تخطيط الكيبورد بالعربي والإنجليزي — تلقائيًا أو باختصار</strong></p>
<p align="center">مجاني ومفتوح المصدر · يعمل محليًا دون حساب أو اشتراك</p>
<p align="center"><strong>العربية</strong> | <a href="README.en.md" lang="en">English</a> · <a href="https://github.com/SammlyCode/sammly-keyswitch/releases/tag/v1">تحميل الإصدار 1</a> · <a href="https://sammly.com">Sammly | صمملي</a></p>

<p align="center"><img src="docs/visuals/keyswitch-overview.png" width="100%" alt="Sammly KeySwitch: Arabic and English automatic keyboard layout correction"></p>

## ما هو Sammly KeySwitch؟

هل كتبت بالعربية والكيبورد مضبوط على الإنجليزية، أو العكس؟ يحوّل التطبيق المفاتيح المكتوبة إلى اللغة المقصودة. يصحّح الكلمات الواضحة تلقائيًا عند ضغط **المسافة (Space)**، أو يحوّل النص المحدد باستخدام اختصار لوحة المفاتيح. التطبيق **ليس أداة ترجمة**.

## تحميل الإصدار 1

| النظام | التثبيت | نسخة محمولة | بصمات التحقق |
|---|---|---|---|
| macOS · Universal | [تحميل DMG](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg) | — | [SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg.sha256) |
| Windows · x64 (Intel / AMD) | [تحميل Setup](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe) | [تحميل ZIP](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip) | [SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe.sha256) · [بصمة ZIP](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip.sha256) |
| Windows · ARM64 | [تحميل Setup](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe) | [تحميل ZIP](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip) | [SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe.sha256) · [بصمة ZIP](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip.sha256) |

[جميع ملفات الإصدار](https://github.com/SammlyCode/sammly-keyswitch/releases/tag/v1) · [تحميل الكود المصدري](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip) · [بصمة الكود المصدري](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip.sha256)

**الأنظمة المدعومة:** macOS 13 أو أحدث (Intel وApple Silicon)، وWindows 11 بمعماريتي x64 وARM64. اختُبر الماك فعليًا على Apple Silicon ولم يُختبر على جهاز Intel، واختُبرت نسختا ويندوز في بيئات Windows المستضافة. راجع [تقرير التحقق](docs/VALIDATION.md) للتفاصيل والقيود.

## كيف تستخدمه؟

![طريقة العمل: اكتب بشكل طبيعي واضغط المسافة أو حدد النص واستخدم الاختصار](docs/visuals/keyswitch-how-it-works.png)

| طريقة التصحيح | macOS | Windows |
|---|---|---|
| التصحيح التلقائي | Space (المسافة) | Space (المسافة) |
| التصحيح اليدوي بعد تحديد النص | Control + Option + L | Ctrl + Alt + L |

| قبل التصحيح | بعد التصحيح |
|---|---|
| `hgsghl` + Space | السلام |
| `ugd;l` + Space | عليكم |
| `lpl]` + Space | محمد |
| `اثممخ` + Space | hello |

التصحيح التلقائي يركّز على الأخطاء التي يتعرف عليها بدرجة ثقة مناسبة، وليس كل الكلمات. لو لم تُصحّح كلمة، حدّدها واستخدم الاختصار اليدوي. ويمكن للتطبيق تبديل لغة الكيبورد بعد التحقق من التصحيح إذا كانت اللغة المطلوبة مثبتة بالفعل.

## التثبيت والبدء السريع

![البدء السريع: التحميل والتثبيت ومنح صلاحية الوصول على الماك والكتابة](docs/visuals/keyswitch-quick-start.png)

### على الماك — macOS

1. حمّل ملف DMG وتحقق من بصمة SHA-256، ثم افتحه واسحب **Sammly KeySwitch.app** إلى مجلد **Applications**.
2. افتح التطبيق من Applications. الإصدار موقّع بشهادة Developer ID لكنه **غير موثّق لدى Apple (Notarization)**. لو منع النظام تشغيله، وبعد التأكد من المصدر والبصمة، افتح إعدادات النظام ← الخصوصية والأمان ← **Open Anyway / الفتح على أي حال**. لا تعطّل Gatekeeper.
3. راجع إعدادات التشغيل الأولى، وامنح صلاحية **Accessibility / تسهيلات الاستخدام** من إعدادات النظام ← الخصوصية والأمان ← Accessibility. يبدأ التطبيق العمل عند اكتشاف الصلاحية.
4. أضف تخطيطي **Arabic – PC** و**ABC/US English** من إعدادات الكيبورد، وتحكّم في التطبيق من أيقونته في شريط القوائم.

### على ويندوز — Windows

1. حمّل المثبت المناسب لمعمارية جهازك (x64 لأغلب أجهزة Intel وAMD)، وتحقق من بصمة SHA-256 ثم افتح Setup.exe. أو فك ضغط النسخة المحمولة Portable ZIP وشغّل التطبيق.
2. حزم ويندوز **غير موقّعة رقميًا** وقد يظهر تنبيه SmartScreen عن ناشر غير معروف. لا تتابع إلا إذا وثقت في المصدر وتحققت من البصمة، ولا تعطّل حماية ويندوز.
3. راجع إعدادات التشغيل الأولى، وأضف **Arabic (101)** و**English (US)** من إعدادات اللغة في ويندوز. تحكّم في التطبيق من الأيقونة بجانب الساعة.

التصحيح وتبديل اللغة وتوافق المتصفح مفعّلة افتراضيًا في التثبيت الجديد. بدء التشغيل محدد مسبقًا في الإعداد الأول مع موافقتك، وتُحفظ إعداداتك السابقة عند التحديث.

## لماذا Sammly KeySwitch؟

![مجاني ومفتوح المصدر؛ تصحيح تلقائي ويدوي يعمل محليًا على ماك وويندوز](docs/visuals/keyswitch-features.png)

- تصحيح العربية والإنجليزية تلقائيًا عند ضغط المسافة، أو يدويًا للنص المحدد.
- تبديل لغة الكيبورد بعد التحقق من التصحيح عند توفر اللغتين.
- تحكّم من شريط النظام: التفعيل، التصحيح التلقائي، تبديل اللغة، توافق المتصفح، بدء التشغيل والخروج.
- يعمل محليًا دون حساب أو اشتراك أو تتبع أو تسجيل دائم لضغطات المفاتيح.
- اختُبر في TextEdit وChrome وSafari وStickies على الماك، وNotepad وEdge وChrome على ويندوز. قد يختلف التوافق حسب المحرر.

## الخصوصية والصلاحيات والقيود

صلاحية Accessibility على الماك مطلوبة لقراءة واستبدال النص في المحررات المدعومة. يستخدم ويندوز واجهات الإدخال وUI Automation. قد يستخدم وضع توافق المتصفح الحافظة مؤقتًا ويحاول استعادتها بطريقة محمية؛ قد تلاحظ برامج إدارة الحافظة النص المؤقت، ولا يمكن ضمان الاستعادة دائمًا. عطّل توافق المتصفح إن كنت تفضّل عدم استخدام هذا المسار.

يحاول التطبيق تجنّب كلمات المرور والأكواد والروابط والمسارات والحقول غير المدعومة، لكن الكشف والتوافق ليسا مضمونين في كل الحالات. أوقف التصحيح قبل إدخال بيانات حساسة أو تحرير نص مهم غير محفوظ، وراجع النص الناتج واستخدم التراجع عند الحاجة. لا يعترض الوضع التلقائي زر Enter في تطبيقات المحادثة. يدعم US QWERTY وArabic PC/101؛ قد يرفض النص المختلط أو التصحيحات الملتبسة.

**الإيقاف أو الإزالة:** عطّل Auto Correct للإبقاء على التصحيح اليدوي، أو عطّل Enabled/اختر Quit لإيقاف التصحيح. على الماك، أوقف Launch at login واخرج من البرنامج واحذفه من Applications، ويمكن إزالة صلاحية Accessibility. على ويندوز، اخرج منه ثم احذفه من إعدادات التطبيقات المثبتة؛ وللنسخة المحمولة، أوقف بدء التشغيل واخرج واحذف المجلد المستخرج.

## خدمة مجانية ومفتوحة المصدر

يقدّم [صمملي لحلول الأعمال التقنية | Sammly Business Solutions](https://sammly.com) التطبيق كخدمة مجانية للجميع. الكود متاح برخصة [MIT](LICENSE)، باستثناء علامة صمملي التجارية والشعار وملفات الهوية البصرية.

[English guide](README.en.md) · [البناء من المصدر](docs/BUILD.md) · [الأمان والخصوصية](SECURITY.md) · [تقرير التحقق](docs/VALIDATION.md) · [ملاحظات الإصدار](docs/RELEASE-NOTES.md) · [الإبلاغ عن مشكلة](https://github.com/SammlyCode/sammly-keyswitch/issues)

الصور رسومات توضيحية لطريقة الاستخدام، وليست لقطات شاشة فعلية. عند الإبلاغ عن مشكلة، اذكر إصدار النظام وتخطيط الكيبورد والمحرر ومثالًا غير حساس.
