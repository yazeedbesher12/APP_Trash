# تشغيل واجهة WISBIN على Raspberry Pi

هذه الحزمة تحول `WisbinKiosk.jsx` إلى تطبيق React/Vite يعمل محلياً على الرازبيري بدون الحاجة إلى الإنترنت بعد البناء الأول.

## 1. نقل الحزمة

فك ضغط الحزمة، ثم اجعل اسم ومكان مجلد المشروع هكذا بالضبط:

```text
/home/اسم_المستخدم/wisbin-kiosk
```

من Terminal داخل الرازبيري:

```bash
cd ~/wisbin-kiosk
chmod +x scripts/install-on-pi.sh
./scripts/install-on-pi.sh
```

التثبيت الأول يحتاج اتصالاً بالإنترنت لتنزيل React وVite. بعد اكتماله تعمل الواجهة محلياً.

## 2. إعداد التشغيل التلقائي والشاشة

شغل:

```bash
sudo raspi-config
```

ثم:

1. فعّل الإقلاع إلى سطح المكتب مع تسجيل الدخول التلقائي `Desktop Auto Login`.
2. من `Display Options > Screen Blanking` اختر `No` حتى لا تنطفئ الشاشة.
3. اختر `Finish` ثم أعد التشغيل:

```bash
sudo reboot
```

بعد الإقلاع سيعمل السيرفر المحلي، ثم يفتح Chromium تلقائياً بوضع Kiosk على كامل الشاشة. إذا أغلق Chromium أو تعطل، يعاد فتحه بعد ثانيتين.

## 3. فحص التشغيل قبل إعادة التشغيل

```bash
systemctl --user status wisbin-web.service
curl http://127.0.0.1:4173
```

يجب أن تكون حالة الخدمة `active (running)`، وأن يعيد أمر `curl` محتوى HTML.

## 4. تعديل الواجهة لاحقاً

بعد تعديل `src/WisbinKiosk.jsx` نفّذ:

```bash
cd ~/wisbin-kiosk
npm run build
```

ثم أعد تحميل الصفحة أو أعد تشغيل الرازبيري.

## ملاحظة مهمة

الواجهة الحالية تعمل بوضع المحاكاة. تشغيل الكاميرا والموديل والموتورات الحقيقي يحتاج ربط React مع برنامج الرازبيري عبر API أو WebSocket؛ إعداد Kiosk هنا مسؤول فقط عن إبقاء الواجهة مفتوحة دائماً.
