"""Runs the automated tests on a computer without a C++ compiler.

`flutter test` compiles the sound engine for the host first, which needs
Visual Studio on Windows. The tests never play sound, so this script copies
the project to build/test_host, swaps the sound package for a silent stand-in
and runs them there. The project itself is not modified.

    python tool/run_tests.py [path to the flutter command] [test files...]
"""
import pathlib
import shutil
import subprocess
import sys

root = pathlib.Path(__file__).resolve().parent.parent
host = root / 'build' / 'test_host'
stub = host / 'silent_audio'

STUB = '''import 'package:flutter_scene/audio.dart';

/// Stand-in used by the tests only: accepts the engine's API, plays nothing.
class SoloudAudioEngine extends AudioEngine {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
'''


def main():
    args = sys.argv[1:]
    flutter = args[0] if args else 'flutter'
    for name in ('lib', 'test', 'assets', 'hook', 'flutter_scene_generated'):
        shutil.rmtree(host / name, ignore_errors=True)
        if (root / name).exists():
            shutil.copytree(root / name, host / name)
    for name in ('pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml'):
        shutil.copy2(root / name, host / name)
    (stub / 'lib').mkdir(parents=True, exist_ok=True)
    (stub / 'lib' / 'flutter_scene_soloud.dart').write_text(STUB, encoding='utf8')
    (stub / 'pubspec.yaml').write_text(
        'name: flutter_scene_soloud\nversion: 0.3.0\nenvironment:\n  sdk: ^3.14.4\n'
        'dependencies:\n  flutter:\n    sdk: flutter\n  flutter_scene: any\n', encoding='utf8')
    (host / 'pubspec_overrides.yaml').write_text(
        'dependency_overrides:\n  flutter_scene_soloud:\n    path: silent_audio\n', encoding='utf8')
    return subprocess.call([flutter, 'test', *args[1:]], cwd=host, shell=sys.platform == 'win32')


if __name__ == '__main__':
    sys.exit(main())
