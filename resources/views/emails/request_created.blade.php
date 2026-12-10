<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>New Service Request</title>
</head>
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                   style="max-width:560px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(11,61,92,.06);">

                {{-- Header --}}
                <tr>
                    <td style="background:#0b3d5c;padding:22px 26px;color:#ffffff;">
                        <div style="font-size:20px;font-weight:700;letter-spacing:.2px;">Nearby Fundi</div>
                        <div style="font-size:13px;opacity:.8;margin-top:3px;">New Service Request</div>
                    </td>
                </tr>
                <tr><td style="height:4px;background:linear-gradient(90deg,#0f766e 0%,#10b981 100%);font-size:0;line-height:0;">&nbsp;</td></tr>

                {{-- Body --}}
                <tr>
                    <td style="padding:26px;">
                        <h2 style="margin:0 0 8px;font-size:19px;font-weight:700;color:#0b3d5c;">You have a new request</h2>

                        <p style="margin:0 0 8px;font-size:14px;line-height:1.6;color:#1d2b36;">
                            Hello Fundi,
                        </p>
                        <p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#4b5563;">
                            You have received a new service request from <strong>{{ $customerName }}</strong>. Please log in to the app to accept or reject it.
                        </p>

                        {{-- Detail rows --}}
                        <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                               style="background:#f4f7f6;border-radius:12px;overflow:hidden;margin-bottom:18px;">
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:38%;">Service</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $service }}</td>
                            </tr>
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:38%;">Customer</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $customerName }}</td>
                            </tr>
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:38%;">Request ID</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">#{{ $requestId }}</td>
                            </tr>
                        </table>

                        {{-- Description --}}
                        <div style="margin:18px 0 8px;font-size:13px;font-weight:700;color:#1d2b36;text-transform:uppercase;letter-spacing:.5px;">
                            Description
                        </div>
                        <div style="background:#f4f7f6;border-radius:12px;padding:12px 16px;font-size:14px;line-height:1.6;white-space:pre-line;color:#1d2b36;margin-bottom:16px;">
                            {{ $description }}
                        </div>

                        {{-- Action Button --}}
                        <p style="margin:22px 0 0;text-align:center;">
                            <a href="{{ config('app.url') }}/requests/{{ $requestId }}"
                               style="display:inline-block;background:#0b3d5c;color:#ffffff;text-decoration:none;font-weight:700;font-size:14px;padding:12px 28px;border-radius:10px;">
                                View Request
                            </a>
                        </p>
                    </td>
                </tr>

                {{-- Footer --}}
                <tr>
                    <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                        This is an automatic message from Nearby Fundi.
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>