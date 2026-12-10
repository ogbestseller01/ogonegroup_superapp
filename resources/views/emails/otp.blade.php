<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Your NearbyFundi code</title>
</head>
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                   style="max-width:520px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(11,61,92,.06);">

                {{-- Header --}}
                <tr>
                    <td style="background:#0b3d5c;padding:22px 26px;color:#ffffff;">
                        <div style="font-size:20px;font-weight:700;letter-spacing:.2px;">Nearby Fundi</div>
                        <div style="font-size:13px;opacity:.8;margin-top:3px;">Account security</div>
                    </td>
                </tr>
                <tr><td style="height:4px;background:linear-gradient(90deg,#0f766e 0%,#10b981 100%);font-size:0;line-height:0;">&nbsp;</td></tr>

                {{-- Body --}}
                <tr>
                    <td style="padding:28px 26px;">
                        <h2 style="margin:0 0 10px;font-size:19px;font-weight:700;color:#0b3d5c;">
                            {{ $type === 'password_reset' ? 'Password reset code' : 'Verification code' }}
                        </h2>
                        <p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#4b5563;">
                            Hello <strong style="color:#1d2b36;">{{ $name }}</strong>, use this code to
                            {{ $type === 'password_reset' ? 'reset your password' : 'verify your account' }}:
                        </p>

                        <div style="background:#f4f7f6;border:1px dashed #0f766e;border-radius:12px;padding:22px;text-align:center;">
                            <div style="font-size:12px;color:#6b7280;text-transform:uppercase;letter-spacing:1.5px;margin-bottom:8px;">Your code</div>
                            <div style="font-size:34px;font-weight:700;letter-spacing:10px;color:#0b3d5c;font-family:'Courier New',monospace;">
                                {{ $otp }}
                            </div>
                        </div>

                        <p style="margin:18px 0 0;font-size:14px;line-height:1.6;color:#4b5563;">
                            <span style="display:inline-block;background:#eef4f8;color:#0b3d5c;font-size:12px;font-weight:700;padding:4px 10px;border-radius:999px;">⏱ Expires in {{ $expiresIn ?? 10 }} minutes</span>
                        </p>

                        <p style="margin:18px 0 0;font-size:13px;line-height:1.6;color:#6b7280;">
                            Never share this code. If you did not request it, please ignore this email.
                        </p>
                    </td>
                </tr>

                {{-- Footer --}}
                <tr>
                    <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                        This is an automated message from NearbyFundi. Please do not reply.
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>