"""Exercise the release workflow's signing step with fake tools and credentials.

Run: python3 -m unittest discover -s packaging/macos -p 'test_*.py'
No Keychain, Apple or GitHub service is accessed.
"""
import base64
import os
from pathlib import Path
import subprocess
import tempfile
import textwrap
import unittest

ROOT = Path(__file__).resolve().parents[2]


def signing_step():
    source = (ROOT / '.github/workflows/release.yml').read_text()
    block = source.split('      - name: Signing\n', 1)[1].split('        run: |\n', 1)[1]
    lines = []
    for line in block.splitlines():
        if line.strip() and not line.startswith('          '):
            break
        lines.append(line)
    return 'set -euo pipefail\n' + textwrap.dedent('\n'.join(lines))


class SigningWorkflow(unittest.TestCase):
    def run_signing(self, **changes):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            tools = root / 'bin'
            tools.mkdir()
            security = tools / 'security'
            security.write_text('''#!/bin/bash
case "$1" in
  find-identity) printf '  1) 1111111111111111111111111111111111111111 "Developer ID Application: Test"\n' ;;
  list-keychains) printf '"/tmp/fake-login.keychain-db"\n' ;;
esac
''')
            notary = tools / 'xcrun'
            notary.write_text('''#!/bin/bash
set -euo pipefail
printf 'notary invoked\n' >> "$RUNNER_TEMP/calls"
if [[ " $* " == *" --key "* ]]; then
  test -f "$RUNNER_TEMP/notary-key.p8"
  test "$(ls -l "$RUNNER_TEMP/notary-key.p8" | cut -c2-10)" = rw-------
fi
''')
            security.chmod(0o755)
            notary.chmod(0o755)
            env = {
                'PATH': str(tools) + os.pathsep + '/usr/bin:/bin:/usr/sbin:/sbin',
                'RUNNER_TEMP': str(root), 'GITHUB_ENV': str(root / 'github.env'),
                'APPLE_CERTIFICATE_P12': base64.b64encode(b'fake archive').decode(),
                'APPLE_CERTIFICATE_PASSWORD': 'fake certificate password',
                'APPLE_CERTIFICATE_SHA1': '1' * 40,
                'APPLE_API_KEY_P8': 'TEST_PRIVATE_KEY_DO_NOT_LOG',
                'APPLE_API_KEY_ID': 'EXAMPLEKEY', 'APPLE_API_ISSUER_ID': 'example-issuer',
                'APPLE_ID': '', 'APPLE_TEAM_ID': '', 'APPLE_APP_PASSWORD': '',
                **changes,
            }
            result = subprocess.run(['bash', '-c', signing_step()], env=env, text=True, capture_output=True)
            written = (root / 'github.env').read_text() if (root / 'github.env').exists() else ''
            calls = (root / 'calls').read_text() if (root / 'calls').exists() else ''
            private_files = [p.name for p in root.iterdir() if p.name in {'certificate.p12', 'notary-key.p8'}]
            self.assertNotIn('TEST_PRIVATE_KEY_DO_NOT_LOG', result.stdout + result.stderr)
            self.assertNotIn('fake certificate password', result.stdout + result.stderr)
            self.assertEqual(private_files, [])
            return result, written, calls

    def test_api_notarization_uses_pinned_identity_and_cleans_files(self):
        result, written, calls = self.run_signing()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('APPLE_SIGN_IDENTITY=' + '1' * 40, written)
        self.assertIn('APPLE_NOTARY_PROFILE=hyperbox', written)
        self.assertEqual(calls.count('notary invoked'), 1)

    def test_configured_signing_requires_the_certificate_archive(self):
        result, written, calls = self.run_signing(APPLE_CERTIFICATE_P12='')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(written, '')
        self.assertEqual(calls, '')

    def test_another_valid_identity_cannot_replace_the_pinned_certificate(self):
        result, written, calls = self.run_signing(APPLE_CERTIFICATE_SHA1='2' * 40)
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('APPLE_SIGN_IDENTITY=', written)
        self.assertEqual(calls, '')

    def test_partial_api_credentials_fail_instead_of_falling_back(self):
        result, written, calls = self.run_signing(APPLE_API_ISSUER_ID='', APPLE_ID='legacy-user',
                                                  APPLE_TEAM_ID='legacy-team', APPLE_APP_PASSWORD='legacy-secret')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('APPLE_NOTARY_PROFILE=', written)
        self.assertEqual(calls, '')

    def test_legacy_auth_remains_available_without_api_credentials(self):
        result, written, calls = self.run_signing(APPLE_API_KEY_P8='', APPLE_API_KEY_ID='', APPLE_API_ISSUER_ID='',
                                                  APPLE_ID='legacy-user', APPLE_TEAM_ID='legacy-team',
                                                  APPLE_APP_PASSWORD='legacy-secret')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('APPLE_NOTARY_PROFILE=hyperbox', written)
        self.assertEqual(calls.count('notary invoked'), 1)


if __name__ == '__main__':
    unittest.main()
