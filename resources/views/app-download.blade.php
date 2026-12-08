@php
    $words = [
        'en' => ['title' => 'Download OG Plus', 'tag' => 'All your services, one app.',
                 'ios' => 'Download on the App Store', 'android' => 'Get it on Google Play',
                 'soon' => 'coming soon', 'invalid' => 'This QR code has expired or is not valid.'],
        'sw' => ['title' => 'Pakua OG Plus', 'tag' => 'Huduma zako zote, app moja.',
                 'ios' => 'Pakua kwenye App Store', 'android' => 'Pakua kwenye Google Play',
                 'soon' => 'inakuja hivi karibuni', 'invalid' => 'QR hii imeisha muda au si sahihi.'],
    ][$lang];
@endphp
<!doctype html>
<html lang="{{ $lang }}">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ $words['title'] }}</title>
    <style>
        body { margin:0; min-height:100vh; display:flex; align-items:center; justify-content:center;
               font-family:system-ui,Arial,sans-serif; background:#0f1f45; color:#fff; text-align:center }
        main { width:100%; max-width:340px; padding:24px }
        img  { width:96px; height:96px; object-fit:contain; background:#fff; border-radius:22px; padding:8px }
        .btn { display:block; margin:14px 0; padding:16px; border-radius:12px; font-weight:700;
               text-decoration:none; color:#fff; border:2px solid #f2c14e }
        .main { background:#f2c14e; color:#0f1f45 }
        .off  { opacity:.5 }
        .lang a { color:#fff; margin:0 8px }
    </style>
</head>
<body>
<main>
    <img src="{{ rtrim(config('app.url'), '/') }}/all_images/logo.png" alt="OG Plus">
    <h1>OG Plus</h1>

    @if ($qr)
        <p>{{ $words['tag'] }}</p>

        @foreach (['ios', 'android'] as $platform)
            @if ($qr->{$platform . '_url'})
                <a class="btn {{ $device === $platform ? 'main' : '' }}"
                   href="{{ rtrim(config('app.url'), '/') }}/api/v28/d/{{ $qr->token }}/go/{{ $platform }}">{{ $words[$platform] }}</a>
            @else
                <span class="btn off">{{ $platform === 'ios' ? 'iPhone' : 'Android' }}: {{ $words['soon'] }}</span>
            @endif
        @endforeach
    @else
        <p>{{ $words['invalid'] }}</p>
    @endif
    <p class="lang"><a href="?lang=en">English</a> <a href="?lang=sw">Kiswahili</a></p>
</main>
</body>
</html>