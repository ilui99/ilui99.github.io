# Supabase email OTP setup for Ilui Studio

The frontend now asks for the signup email code and verifies it with `auth.verifyOtp({ email, token, type: 'signup' })`. For this to work, Supabase must send the numeric token in the Confirm sign up email template.

1. Open Supabase Dashboard → Authentication → Email Templates → Confirm signup.
2. Put `{{ .Token }}` in the template body, for example:

```html
<h2>Подтвердите адрес электронной почты</h2>
<p>Введите этот одноразовый код в Ilui Studio:</p>
<p style="font-size:28px;font-weight:700;letter-spacing:8px">{{ .Token }}</p>
<p>Если вы не создавали аккаунт, проигнорируйте это письмо.</p>
```

3. Keep Confirm email enabled in Authentication → Sign In / Providers → Email.
4. Set Site URL to `https://ilui99.github.io` and add the exact redirect URLs used by the site to the redirect allow list.
5. Configure custom SMTP for production. Supabase's built-in email service is restricted to pre-authorized team addresses and low test limits; custom SMTP is needed for arbitrary new users.
6. Keep OTP expiry at a short period (for example 3600 seconds or less), and set a resend rate limit.

This project-side change does not fix an existing `Database error saving new user` trigger failure. Run `SUPABASE_SIGNUP_DIAGNOSTIC.sql`, then compare the failing signup timestamp with Supabase Auth Logs and Postgres Logs. Do not drop or replace unknown `auth.users` triggers until their definitions and dependencies are reviewed.

Current frontend flow: signUp with email+password → OTP form if Supabase returns no session → verifyOtp type `signup`. Password login remains available after verification.
