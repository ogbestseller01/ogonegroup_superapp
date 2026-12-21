<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Account approved</title>
</head>
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                   style="max-width:520px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(11,61,92,.06);">
                <tr>
                    <td style="background:#0b3d5c;padding:22px 26px;color:#ffffff;">
                        <div style="font-size:20px;font-weight:700;letter-spacing:.2px;">{{ $appName }}</div>
                        <div style="font-size:13px;opacity:.8;margin-top:3px;">Account approved</div>
                    </td>
                </tr>
                <tr><td style="height:4px;background:linear-gradient(90deg,#0f766e 0%,#10b981 100%);font-size:0;line-height:0;">&nbsp;</td></tr>
                <tr>
                    <td style="padding:26px;">
                        <div style="display:inline-block;background:#f0fdf4;color:#15803d;font-size:12px;font-weight:700;padding:4px 12px;border-radius:999px;margin-bottom:12px;">
                            ✅ Approved
                        </div>
                        <h2 style="margin:0 0 8px;font-size:19px;font-weight:700;color:#0b3d5c;">Congratulations, {{ $name }}!</h2>
                        <p style="margin:0 0 16px;font-size:14px;line-height:1.6;color:#4b5563;">
                            Your fundi account has been approved. You can now log in to the app and start getting jobs.
                        </p>

                        @if (!empty($trialDays) && !empty($expiresAt))
                            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                                   style="background:#f4f7f6;border-radius:12px;font-size:14px;overflow:hidden;">
                                <tr>
                                    <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:42%;">Free trial</td>
                                    <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $trialDays }} {{ $trialDays === 1 ? 'day' : 'days' }}</td>
                                </tr>
                                <tr>
                                    <td style="padding:11px 16px;color:#6b7280;">Trial ends</td>
                                    <td style="padding:11px 16px;font-weight:700;">
                                        {{ $expiresAt->copy()->timezone('Africa/Dar_es_Salaam')->format('d M Y, H:i') }} (EAT)
                                    </td>
                                </tr>
                            </table>
                        @endif

                        @if (!empty($appUrl))
                            <p style="margin:22px 0 0;text-align:center;">
                                <a href="{{ $appUrl }}"
                                   style="display:inline-block;background:#0b3d5c;color:#ffffff;text-decoration:none;font-weight:700;font-size:14px;padding:12px 28px;border-radius:10px;">
                                    Open {{ $appName }}
                                </a>
                            </p>
                        @endif
                    </td>
                </tr>
                <tr>
                    <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                        This is an automated message from {{ $appName }}. Please do not reply.
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>