"""Isolated SwiftData migration/persistence checks; never opens the app store."""
import pathlib
import subprocess
import tempfile

root = pathlib.Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory(prefix='river-reflection-') as temporary:
    folder = pathlib.Path(temporary)
    # Models only need the stored enum, not its UIKit color rendering extension.
    palette = (root / 'TimeRiver/Palette.swift').read_text()
    enum = palette[palette.index('enum ColorValue:'):palette.index('extension ColorValue')]
    stub = folder / 'ColorValue.swift'
    stub.write_text(enum)
    binary = folder / 'reflection-check'
    subprocess.run(['xcrun', 'swiftc', '-parse-as-library', '-o', str(binary),
                    str(stub), str(root / 'TimeRiver/Models.swift'),
                    str(root / 'TimeRiver/TimeLogic.swift'),
                    str(root / 'test/ReflectionChecks.swift')], check=True)
    for phase in ['seed', 'write', 'reopen', 'cleared']:
        subprocess.run([str(binary), phase, str(folder / 'isolated.store')], check=True)
