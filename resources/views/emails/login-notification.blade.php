<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>New sign-in</title>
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
                        <div style="font-size:13px;opacity:.8;margin-top:3px;">Security notification</div>
                    </td>
                </tr>
                <tr><td style="height:4px;background:linear-gradient(90deg,#0f766e 0%,#10b981 100%);font-size:0;line-height:0;">&nbsp;</td></tr>

                {{-- Body --}}
                <tr>
                    <td style="padding:26px;">
                        <h2 style="margin:0 0 6px;font-size:19px;font-weight:700;color:#0b3d5c;">New sign-in to your account</h2>
                        <p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#4b5563;">
                            Hello <strong style="color:#1d2b36;">{{ $userName }}</strong>, your account was just signed in to:
                        </p>

                        {{-- Details table --}}
                        <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                               style="background:#f4f7f6;border-radius:12px;font-size:14px;overflow:hidden;">
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:38%;">Time</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $details['when'] }}</td>
                            </tr>
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;">Device</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $details['device'] }}</td>
                            </tr>
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;">IP address</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $details['ip'] }}</td>
                            </tr>
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;">Location</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $details['location'] }}</td>
                            </tr>
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;">Method</td>
                                <td style="padding:11px 16px;font-weight:700;">{{ $details['method'] }}</td>
                            </tr>
                        </table>

                        {{-- Was this you? --}}
                        <div style="margin-top:20px;background:#f0fdf4;border:1px solid #bbf7d0;border-radius:12px;padding:14px 16px;">
                            <div style="font-size:14px;line-height:1.6;color:#166534;">
                                <strong>If this was you:</strong> no action is needed.
                            </div>
                        </div>

                        <div style="margin-top:12px;background:#fdecee;border:1px solid #fecaca;border-radius:12px;padding:14px 16px;">
                            <div style="font-size:14px;line-height:1.6;color:#991b1b;">
                                <strong>If this was not you:</strong> open the app, tap "Forgot password" to set a new password, then log out of all devices.
                            </div>
                        </div>
                    </td>
                </tr>

                {{-- Footer --}}
                <tr>
                    <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                        You receive this email every time someone signs in to your Nearby Fundi account.
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>