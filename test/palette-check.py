"""Check normal text contrast against every opaque themed surface (WCAG AA)."""
import pathlib
import re

source = (pathlib.Path(__file__).resolve().parents[1] / 'TimeRiver/Palette.swift').read_text()
pairs = {name: (int(light, 16), int(dark, 16)) for name, light, dark in
         re.findall(r'static let (\w+) = adaptive\(0x([0-9A-F]+), 0x([0-9A-F]+)\)', source)}


def luminance(value):
    channels = [((value >> n) & 255) / 255 for n in (16, 8, 0)]
    linear = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in channels]
    return sum(v * weight for v, weight in zip(linear, (0.2126, 0.7152, 0.0722)))


def contrast(a, b):
    low, high = sorted((luminance(a), luminance(b)))
    return (high + 0.05) / (low + 0.05)


for index, mode in enumerate(('light', 'dark')):
    checks = [(text, background) for text in
              ('ink', 'inkSoft', 'mint', 'mintDeep', 'blue', 'purple', 'peach', 'pink', 'green',
               'indigo', 'red', 'amber', 'teal')
              for background in ('page', 'surface', 'inset', 'accentSurface')]
    checks += [('onButton', 'button'), ('activityInk', 'activityBackground'),
               ('activitySecondary', 'activityBackground'), ('activityInk', 'activityControl')]
    for text, background in checks:
        ratio = contrast(pairs[text][index], pairs[background][index])
        assert ratio >= 4.5, f'{mode}: {text}/{background} = {ratio:.2f}:1'
    print(f'PASS {mode}: {len(checks)} text/surface pairs >= 4.5:1')
