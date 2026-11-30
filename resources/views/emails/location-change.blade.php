<!DOCTYPE html>
<html lang="{{ $m['locale'] }}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $m['title'] }}</title>
</head>
@php
    $accent = ['submitted' => '#b45309', 'approved' => '#15803d', 'rejected' => '#b91c1c'][$m['type']] ?? '#0f2a4a';
@endphp
<body style="margin:0;padding:0;background:#f3f4f6;font-family:Arial,Helvetica,sans-serif;color:#111827;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f3f4f6;padding:24px 12px;">
<tr><td align="center">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:600px;background:#ffffff;border-radius:12px;overflow:hidden;">
        <tr><td style="background:{{ $accent }};padding:20px 24px;color:#ffffff;font-size:19px;font-weight:bold;">
            {{ $m['title'] }}
        </td></tr>
        <tr><td style="padding:24px;font-size:14px;line-height:1.6;">
            <p style="margin:0 0 8px;">{{ $m['greeting'] }}</p>
            <p style="margin:0 0 18px;">{{ $m['intro'] }}</p>

            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="margin-bottom:18px;">
                @foreach ($m['rows'] as $label => $value)
                    <tr>
                        <td style="padding:5px 12px 5px 0;color:#6b7280;width:130px;vertical-align:top;">{{ $label }}</td>
                        <td style="padding:5px 0;font-weight:bold;">{{ $value }}</td>
                    </tr>
                @endforeach
            </table>

            @foreach ($m['locations'] as $location)
                <div style="border:1px solid #e5e7eb;border-radius:8px;padding:12px 14px;margin-bottom:10px;">
                    <div style="color:#6b7280;font-size:12px;">{{ $location['label'] }}</div>
                    <div style="font-weight:bold;">{{ $location['area'] }}</div>
                    @if ($location['url'])
                        <a href="{{ $location['url'] }}" style="color:#1d4ed8;font-size:13px;">{{ $m['mapText'] }}</a>
                    @endif
                </div>
            @endforeach

            <p style="margin:18px 0 4px;color:#6b7280;">{{ $m['reasonLabel'] }}</p>
            <p style="margin:0 0 16px;white-space:pre-line;">{{ $m['reason'] }}</p>

            @if ($m['type'] === 'rejected' && $m['rejectionReason'])
                <div style="background:#fef2f2;border:1px solid #fecaca;border-radius:8px;padding:12px 14px;margin-bottom:16px;">
                    <div style="color:#b91c1c;font-weight:bold;">{{ $m['rejectionLabel'] }}</div>
                    <div style="white-space:pre-line;">{{ $m['rejectionReason'] }}</div>
                </div>
            @endif

            @if ($m['buttonUrl'])
                <p style="margin:20px 0 4px;">
                    <a href="{{ $m['buttonUrl'] }}" style="display:inline-block;background:#0f2a4a;color:#ffffff;text-decoration:none;padding:12px 22px;border-radius:8px;font-weight:bold;">{{ $m['buttonText'] }}</a>
                </p>
            @endif
        </td></tr>
        <tr><td style="padding:14px 24px;background:#f9fafb;color:#6b7280;font-size:12px;">
            {{ $m['footer'] }}
        </td></tr>
    </table>
</td></tr>
</table>
</body>
</html>
