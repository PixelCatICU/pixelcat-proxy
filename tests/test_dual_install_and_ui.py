import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
DEPLOY = ROOT / 'deploy.sh'
SOURCE = DEPLOY.read_text()


def extract_function(name):
    start_match = re.search(r'^' + name + r'\(\) \{', SOURCE, re.M)
    if not start_match:
        raise AssertionError(f'Function not found: {name}')
    lines = SOURCE[start_match.start():].splitlines(keepends=True)
    collected = []
    in_heredoc = False
    for idx, line in enumerate(lines):
        collected.append(line)
        if '<<EOF' in line and not in_heredoc:
            in_heredoc = True
        elif in_heredoc and line.strip() == 'EOF':
            in_heredoc = False
        elif idx > 0 and not in_heredoc and line == '}\n':
            break
    return ''.join(collected)


class DualInstallAndUiTests(unittest.TestCase):
    def test_help_lists_new_flags_across_all_languages(self):
        for lang in ('zh', 'ru', 'fa'):
            with self.subTest(lang=lang):
                res = subprocess.run(
                    ['bash', str(DEPLOY), '--lang', lang, '--help'],
                    env={**os.environ, 'NO_COLOR': '1'},
                    check=True,
                    capture_output=True,
                    text=True,
                )
                for flag in ('--install-all', '--uninstall-all', '--export-config'):
                    self.assertIn(flag, res.stdout)

    def test_purge_flag_validation(self):
        res = subprocess.run(
            ['bash', str(DEPLOY), '--install-all', '--purge'],
            env={**os.environ, 'NO_COLOR': '1'},
            capture_output=True,
            text=True,
        )
        self.assertNotEqual(res.returncode, 0)
        self.assertIn('--purge', res.stderr)

    def test_uri_builders_and_url_encoding(self):
        script = '\n'.join([
            'set -Eeuo pipefail',
            extract_function('url_encode'),
            extract_function('build_naive_uri'),
            extract_function('build_hy2_uri'),
            'DOMAIN="proxy.example.com"',
            'HTTPS_PORT="8443"',
            'USERNAME="user@name"',
            'PASSWORD="p@ss:/?#% &w"',
            'HY2_DOMAIN="proxy.example.com"',
            'HY2_PORT="443"',
            'HY2_PASSWORD="p@ss:/?#% &w"',
            'HY2_HOP_RANGE="20000-50000"',
            'build_naive_uri',
            'printf "\\n"',
            'build_hy2_uri',
            'printf "\\n"',
            'HY2_HOP_RANGE=""',
            'build_hy2_uri',
            'printf "\\n"',
        ])
        res = subprocess.run(['bash', '-c', script], check=True, capture_output=True, text=True)
        lines = res.stdout.strip().splitlines()
        self.assertEqual(
            lines[0],
            'naive+https://user%40name:p%40ss%3A%2F%3F%23%25%20%26w@proxy.example.com:8443?padding=true#PixelCat-NaiveProxy',
        )
        self.assertEqual(
            lines[1],
            'hysteria2://p%40ss%3A%2F%3F%23%25%20%26w@proxy.example.com:443/?sni=proxy.example.com&mport=20000-50000#PixelCat-Hysteria2',
        )
        self.assertEqual(
            lines[2],
            'hysteria2://p%40ss%3A%2F%3F%23%25%20%26w@proxy.example.com:443/?sni=proxy.example.com#PixelCat-Hysteria2',
        )

    def test_combined_sing_box_json_structure(self):
        script = '\n'.join([
            'set -Eeuo pipefail',
            extract_function('json_escape'),
            extract_function('print_combined_sing_box_config'),
            'DOMAIN="proxy.example.com"',
            'USERNAME="cat"',
            'PASSWORD="secret\\"pass"',
            'HTTPS_PORT="443"',
            'HY2_DOMAIN="proxy.example.com"',
            'HY2_PASSWORD="secret\\"pass"',
            'HY2_PORT="443"',
            'HY2_HOP_RANGE="20000-50000"',
            'HY2_UP_MBPS="0"',
            'HY2_DOWN_MBPS="0"',
            'print_combined_sing_box_config',
        ])
        res = subprocess.run(['bash', '-c', script], check=True, capture_output=True, text=True)
        start = res.stdout.index('{')
        end = res.stdout.rindex('}') + 1
        data = json.loads(res.stdout[start:end])
        self.assertEqual(data['inbounds'][0]['type'], 'mixed')
        outbounds = {o['tag']: o for o in data['outbounds']}
        self.assertEqual(outbounds['proxy']['type'], 'selector')
        self.assertEqual(outbounds['proxy']['outbounds'], ['naive-out', 'hysteria-out'])
        self.assertEqual(outbounds['naive-out']['type'], 'naive')
        self.assertEqual(outbounds['hysteria-out']['type'], 'hysteria2')
        self.assertEqual(outbounds['hysteria-out']['server_ports'], ['20000:50000'])
        self.assertEqual(outbounds['direct']['type'], 'direct')
        self.assertEqual(data['route']['final'], 'proxy')

    def test_dashboard_progress_and_export_without_systemd(self):
        with tempfile.TemporaryDirectory() as temp:
            tmp = Path(temp)
            (tmp / '.env').write_text(
                'DOMAIN="proxy.example.com"\n'
                'USERNAME="cat"\n'
                'PASSWORD="secret"\n'
                'DECOY_DOMAIN="www.bing.com"\n'
                'EMAIL=""\n'
                'HTTP_PORT="80"\n'
                'HTTPS_PORT="443"\n'
            )
            (tmp / '.env.hysteria2').write_text(
                'HY2_DOMAIN="proxy.example.com"\n'
                'HY2_PASSWORD="secret"\n'
                'HY2_PORT="443"\n'
                'HY2_HOP_RANGE="20000-50000"\n'
                'HY2_HOP_IFACE=""\n'
                'HY2_UP_MBPS="0"\n'
                'HY2_DOWN_MBPS="0"\n'
                'HY2_MASQUERADE_URL="https://www.bing.com"\n'
            )
            res = subprocess.run(
                ['bash', str(DEPLOY), '--lang', 'zh', '--export-config'],
                cwd=temp,
                env={**os.environ, 'NO_COLOR': '1'},
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertIn('naive+https://cat:secret@proxy.example.com:443', res.stdout)
            self.assertIn('hysteria2://secret@proxy.example.com:443/?sni=proxy.example.com&mport=20000-50000', res.stdout)
            self.assertIn('"proxy"', res.stdout)

    def test_step_progress_renders_cleanly_in_no_color(self):
        script = '\n'.join([
            'set -Eeuo pipefail',
            'C_RESET="" C_BCYAN="" C_BGREEN="" C_GRAY="" C_BWHITE=""',
            extract_function('ui_step_progress'),
            'ui_step_progress 2 5 "Test Step"',
        ])
        res = subprocess.run(['bash', '-c', script], check=True, capture_output=True, text=True)
        self.assertIn('[2/5]', res.stdout)
        self.assertIn('40%', res.stdout)
        self.assertIn('Test Step', res.stdout)


if __name__ == '__main__':
    unittest.main()
