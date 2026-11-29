# 🖥️ Strix روی سرور ابری + کنترل از گوشی — راهنمای فارسی

## ⚡ خلاصه: فقط یک دستور روی VPS

```bash
bash <(curl -sSL https://raw.githubusercontent.com/arani2020-lgtm/strix/main/setup-strix-server.sh)
```

این یک دستور همهٔ این‌ها را نصب و راه‌اندازی می‌کند:
- **Docker** (موتور اسکن‌های ایزوله Strix)
- **Strix 1.7.1** از Release فورک خودت — خودکار تشخیص معماری می‌دهد (x86_64 یا ARM64) و ویلِ درست را می‌گیرد
- **دستور `strix`** در کل سیستم (venv + wrapper) — اسکن‌ها در `~/strix-workspace` اجرا می‌شوند تا گزارش‌ها جای مشخصی داشته باشند
- **گزارش‌ساز/نمایشگر گزارش** — سرویس `strix-reports` که پوشهٔ `strix_runs/` را روی `http://127.0.0.1:8899` سرو می‌کند (**فقط localhost — هیچ پورتی به اینترنت باز نمی‌شود**)

پیش‌نیاز VPS: اوبونتو/دبیان، حداقل ۲GB رم و ۱۰GB دیسک (مدل LLM ابری است؛ سرور فقط داکر و اسکن را می‌چرخاند).

## 🔑 بعد از نصب — تنظیم کلید مدل

```bash
nano ~/strix-server/strix.env
# LLM_API_KEY=کلید-تو
# STRIX_LLM=openai/gpt-4.1     (یا openrouter/z-ai/glm-5.3 و…)
```
یا هنگام نصب مستقیم بده: `... setup-strix-server.sh --api-key sk-...`

## 🎯 اولین اسکن (روی سرور یا از گوشی با SSH)

```bash
strix -t ./my-app -m quick          # اپلیکیشن محلی
strix -t http://10.0.0.5 -m quick   # هدفی که مجوزش را داری
strix view <run-name>               # خروجی اسکن قبلی
```
گزارش نهایی: `~/strix-workspace/strix_runs/<run>/penetration_test_report.md`

## 📱 اتصال امن از گوشی

1. فایل `strix-connect-termux.sh` را روی گوشی (Termux) بگذار و اجرا کن:
```bash
bash strix-connect-termux.sh user@ip-سرور
```
2. این اسکریپت یک **تونل رمزنگاری‌شدهٔ SSH** باز می‌کند و گزارش‌ها را روی گوشی آینه می‌کند
3. مرورگر گوشی → `http://localhost:8899` → پوشهٔ اسکن → `penetration_test_report.md`
4. برای اسکن از ترمینال گوشی: یک سشن جدید Termux → `ssh user@ip-سرور` → دستور `strix`

### چرا این روش امن است؟
- نمایشگر گزارش فقط روی `127.0.0.1` سرور گوش می‌دهد — از اینترنت قابل دسترسی نیست
- تنها مسیر، تونل SSH است؛ یعنی رمزنگاری سرتاسری + احراز هویت کلید
- توصیه: روی VPS ورود با رمز عبور را ببند و فقط کلید SSH قبول کن (`PasswordAuthentication no` در `/etc/ssh/sshd_config`)

## 🧰 دستورات مدیریتی

| کار | دستور |
|---|---|
| وضعیت نمایشگر گزارش | `systemctl status strix-reports` |
| ری‌استارت نمایشگر | `sudo systemctl restart strix-reports` |
| حذف کامل نصب | `bash setup-strix-server.sh --uninstall` (پوشهٔ گزارش‌ها حفظ می‌شود) |
| بستن اسکن‌های قدیمی | `ls ~/strix-workspace/strix_runs/` |

## ⚠️ تذکرها

- **حقوقی:** فقط روی سیستم‌هایی که مالکشان یا مجوز کتبی تست داری — لاگ‌های VPS و کلید LLM هم قابل ردیابی‌اند
- **هزینه:** مصرف LLM از کلید توست؛ `-m quick` برای شروع، `-m deep` برای ممیزی کامل
- **منابع:** اسکن هم‌زمان چند هدف روی VPS کوچک رم می‌گیرد؛ یکی‌یکی اجرا کن

## 🔗 لینک‌ها

- فورک تو (اسکریپت + Release): https://github.com/arani2020-lgtm/strix
- Release بسته‌ها: https://github.com/arani2020-lgtm/strix/releases/tag/v1.7.1
- مستندات رسمی: https://docs.strix.ai
