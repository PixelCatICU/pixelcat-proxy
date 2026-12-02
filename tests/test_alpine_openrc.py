import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
DEPLOY = ROOT / 'deploy.sh'
INSTALL = ROOT / 'install.sh'
SOURCE = DEPLOY.read_text()
BASH = shutil.which('bash') or '/bin/bash'


def extract_function(name):
    start_match = re.search(r'^' + name + r'\(\) \{', SOURCE, re.M)
    if not start_match:
        raise AssertionError(f'Function not found: {name}')
    lines = SOURCE[start_match.start():].splitlines(keepends=True)
    collected = []
    in_heredoc = None
    for idx, line in enumerate(lines):
        collected.append(line)
        if not in_heredoc:
            if idx > 0 and line == '}\n':
                break
            m = re.search(r"<<-?\s*['\"]?([A-Za-z_][A-Za-z0-9_]*)['\"]?", line)
            if m:
                in_heredoc = m.group(1)
        elif line.strip() == in_heredoc:
            in_heredoc = None
    return ''.join(collected)


def extract_functions(*names):
    return '\n'.join(extract_function(name) for name in names)


def make_exe(path, content):
    path.write_text(content)
    path.chmod(0o755)
    return path


class AlpineOpenRCTests(unittest.TestCase):
    def test_install_sh_syntax_and_posix_lang_parsing(self):
        subprocess.run(['sh', '-n', str(INSTALL)], check=True)
        subprocess.run(['bash', '-n', str(INSTALL)], check=True)

        with tempfile.TemporaryDirectory() as temp:
            tmp = Path(temp)
            bin_dir = tmp / 'bin'
            bin_dir.mkdir()
            src_dir = tmp / 'src' / 'pixelcat-proxy-main'
            src_dir.mkdir(parents=True)
            (src_dir / 'deploy.sh').write_text('#!/usr/bin/env bash\nexit 0\n')
            tarball = tmp / 'archive.tar.gz'
            subprocess.run(['tar', '-czf', str(tarball), '-C', str(tmp / 'src'), 'pixelcat-proxy-main'], check=True)

            make_exe(bin_dir / 'curl', f'#!/bin/sh\nout=""\nwhile [ $# -gt 0 ]; do\n  if [ "$1" = "-o" ]; then out="$2"; shift 2; continue; fi\n  shift\ndone\ncp "{tarball}" "$out"\n')
            make_exe(bin_dir / 'bash', '#!/bin/sh\nprintf "LANG=%s ARGS=%s\\n" "$PIXELCAT_LANG" "$*"\n')
            make_exe(bin_dir / 'apk', '#!/bin/sh\nexit 0\n')

            env = {
                'PATH': f'{bin_dir}:/bin:/usr/bin',
                'BASE_DIR': str(tmp / 'base'),
                'APP_DIR': 'app',
                'NO_COLOR': '1',
            }
            res = subprocess.run(
                ['sh', str(INSTALL), '--lang', 'ru', '--help'],
                env=env,
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertIn('LANG=ru ARGS=./deploy.sh --lang ru --help', res.stdout)

    def test_detect_init_system_and_need_init_system(self):
        funcs = extract_functions('detect_init_system', 'is_openrc', 'need_init_system')
        with tempfile.TemporaryDirectory() as temp:
            tmp = Path(temp)
            openrc_bin = tmp / 'openrc_bin'
            openrc_bin.mkdir()
            make_exe(openrc_bin / 'rc-service', '#!/bin/sh\nexit 0\n')
            make_exe(openrc_bin / 'rc-update', '#!/bin/sh\nexit 0\n')

            res = subprocess.run(
                ['bash', '-c', f'set -Eeuo pipefail\n{funcs}\ndetect_init_system\nneed_init_system\nprintf ":%s" "$INIT_SYSTEM"'],
                env={'PATH': f'{openrc_bin}:/bin:/usr/bin'},
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res.stdout, 'openrc:openrc')

            systemd_bin = tmp / 'systemd_bin'
            systemd_bin.mkdir()
            make_exe(systemd_bin / 'systemctl', '#!/bin/sh\nexit 0\n')
            res_sys = subprocess.run(
                ['bash', '-c', f'set -Eeuo pipefail\n{funcs}\ndetect_init_system'],
                env={'PATH': f'{systemd_bin}:/bin:/usr/bin'},
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res_sys.stdout, 'systemd')

            empty_bin = tmp / 'empty_bin'
            empty_bin.mkdir()
            res_none = subprocess.run(
                [BASH, '-c', f'set -Eeuo pipefail\n{funcs}\nneed_init_system'],
                env={'PATH': str(empty_bin)},
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(res_none.returncode, 0)
            self.assertIn('OpenRC', res_none.stderr)

    def test_write_services_openrc_and_systemd_regression(self):
        funcs = extract_functions(
            'detect_init_system',
            'is_openrc',
            'grant_net_bind_cap',
            'write_service',
            'write_hop_service',
            'write_hy2_service',
        )
        with tempfile.TemporaryDirectory() as temp:
            tmp = Path(temp)
            bin_dir = tmp / 'bin'
            bin_dir.mkdir()
            cap_log = tmp / 'setcap.log'
            make_exe(bin_dir / 'setcap', f'#!/bin/sh\nprintf "%s\\n" "$*" >> "{cap_log}"\n')

            openrc_dir = tmp / 'init.d'
            openrc_dir.mkdir()
            systemd_dir = tmp / 'systemd'
            systemd_dir.mkdir()

            common_vars = f'''
set -Eeuo pipefail
run_as_root() {{ "$@"; }}
warn() {{ printf '%s\\n' "$*" >&2; }}
SERVICE_NAME="pixelcat-naiveproxy"
HY2_SERVICE_NAME="pixelcat-hysteria2"
HY2_HOP_SERVICE_NAME="pixelcat-hysteria2-hop"
INSTALL_DIR="/etc/pixelcat-naiveproxy"
DATA_DIR="/var/lib/pixelcat-naiveproxy"
HY2_INSTALL_DIR="/etc/pixelcat-hysteria2"
HY2_DATA_DIR="/var/lib/pixelcat-hysteria2"
CADDY_BIN="/usr/local/bin/pixelcat-naiveproxy-caddy"
HY2_BIN="/usr/local/bin/pixelcat-hysteria2"
SERVICE_USER="pixelcat-proxy"
SERVICE_GROUP="pixelcat-proxy"
HY2_USE_ACME="false"
HY2_HOP_RANGE="20000-50000"
OPENRC_DIR="{openrc_dir}"
OPENRC_LOG_DIR="/var/log"
OPENRC_RUN_DIR="/run"
SERVICE_FILE="{systemd_dir}/pixelcat-naiveproxy.service"
HY2_SERVICE_FILE="{systemd_dir}/pixelcat-hysteria2.service"
HY2_HOP_SERVICE_FILE="{systemd_dir}/pixelcat-hysteria2-hop.service"
'''
            script_openrc = f'''{common_vars}
INIT_SYSTEM="openrc"
{funcs}
write_service
write_hop_service
write_hy2_service
HY2_HOP_RANGE=""
HY2_SERVICE_NAME="pixelcat-hysteria2-nohop"
write_hy2_service
'''
            subprocess.run(
                ['bash', '-c', script_openrc],
                env={'PATH': f'{bin_dir}:/bin:/usr/bin'},
                check=True,
            )

            naive_init = openrc_dir / 'pixelcat-naiveproxy'
            hop_init = openrc_dir / 'pixelcat-hysteria2-hop'
            hy2_init = openrc_dir / 'pixelcat-hysteria2'
            hy2_nohop_init = openrc_dir / 'pixelcat-hysteria2-nohop'

            for p in (naive_init, hop_init, hy2_init):
                self.assertTrue(p.exists())
                self.assertEqual(stat.S_IMODE(p.stat().st_mode), 0o755)
                subprocess.run(['sh', '-n', str(p)], check=True)

            naive_text = naive_init.read_text()
            self.assertIn('#!/sbin/openrc-run', naive_text)
            self.assertIn('supervisor="supervise-daemon"', naive_text)
            self.assertIn(
                'supervise_daemon_args="-e HOME=/var/lib/pixelcat-naiveproxy -e XDG_DATA_HOME=/var/lib/pixelcat-naiveproxy -e XDG_CONFIG_HOME=/var/lib/pixelcat-naiveproxy"',
                naive_text,
            )
            self.assertIn('export HOME="/var/lib/pixelcat-naiveproxy"', naive_text)
            self.assertIn('export XDG_DATA_HOME="/var/lib/pixelcat-naiveproxy"', naive_text)
            self.assertIn('export XDG_CONFIG_HOME="/var/lib/pixelcat-naiveproxy"', naive_text)
            self.assertIn('"$output_log"', naive_text)
            self.assertIn('eend $?', naive_text)

            hy2_text = hy2_init.read_text()
            self.assertIn('need pixelcat-hysteria2-hop', hy2_text)
            self.assertNotIn('need pixelcat-hysteria2-hop', hy2_nohop_init.read_text())

            caps = cap_log.read_text().splitlines()
            self.assertIn('cap_net_bind_service=+ep /usr/local/bin/pixelcat-naiveproxy-caddy', caps)
            self.assertIn('cap_net_bind_service=+ep /usr/local/bin/pixelcat-hysteria2', caps)

            script_systemd = f'''{common_vars}
INIT_SYSTEM="systemd"
{funcs}
write_service
write_hop_service
write_hy2_service
'''
            subprocess.run(
                ['bash', '-c', script_systemd],
                env={'PATH': f'{bin_dir}:/bin:/usr/bin'},
                check=True,
            )
            self.assertIn('[Unit]', (systemd_dir / 'pixelcat-naiveproxy.service').read_text())
            self.assertIn('AmbientCapabilities=CAP_NET_BIND_SERVICE', (systemd_dir / 'pixelcat-hysteria2.service').read_text())
            self.assertIn('Type=oneshot', (systemd_dir / 'pixelcat-hysteria2-hop.service').read_text())

    def test_openrc_service_lifecycle_helpers(self):
        funcs = extract_functions(
            'detect_init_system',
            'is_openrc',
            'service_is_active',
            'service_is_installed',
            'get_service_state',
            'enable_and_restart_service',
            'stop_service',
            'disable_and_remove_service',
        )
        with tempfile.TemporaryDirectory() as temp:
            tmp = Path(temp)
            bin_dir = tmp / 'bin'
            bin_dir.mkdir()
            openrc_dir = tmp / 'init.d'
            openrc_dir.mkdir()
            run_dir = tmp / 'run'
            run_dir.mkdir()
            log_file = tmp / 'rc.log'
            active_flag = tmp / 'active'

            make_exe(bin_dir / 'rc-update', f'#!/bin/sh\nprintf "rc-update %s\\n" "$*" >> "{log_file}"\n')
            make_exe(
                bin_dir / 'rc-service',
                f'#!/bin/sh\nsvc="$1"; cmd="$2"\nprintf "rc-service %s %s\\n" "$svc" "$cmd" >> "{log_file}"\n'
                f'case "$cmd" in\n'
                f'  status) [ -f "{active_flag}" ] ;;\n'
                f'  start|restart) touch "{active_flag}" ;;\n'
                f'  stop) rm -f "{active_flag}" ;;\n'
                f'esac\n',
            )

            init_file = openrc_dir / 'pixelcat-naiveproxy'
            init_file.write_text('#!/sbin/openrc-run\n')
            pid_file = run_dir / 'pixelcat-naiveproxy.pid'
            pid_file.write_text('1234\n')

            script = f'''
set -Eeuo pipefail
run_as_root() {{ "$@"; }}
INIT_SYSTEM="openrc"
OPENRC_DIR="{openrc_dir}"
OPENRC_RUN_DIR="{run_dir}"
{funcs}
s1="$(get_service_state pixelcat-naiveproxy /etc/systemd/system/pixelcat-naiveproxy.service)"
enable_and_restart_service pixelcat-naiveproxy
s2="$(get_service_state pixelcat-naiveproxy /etc/systemd/system/pixelcat-naiveproxy.service)"
enable_and_restart_service pixelcat-naiveproxy
stop_service pixelcat-naiveproxy
s3="$(get_service_state pixelcat-naiveproxy /etc/systemd/system/pixelcat-naiveproxy.service)"
disable_and_remove_service pixelcat-naiveproxy /etc/systemd/system/pixelcat-naiveproxy.service
s4="$(get_service_state pixelcat-naiveproxy /etc/systemd/system/pixelcat-naiveproxy.service)"
printf "%s,%s,%s,%s\\n" "$s1" "$s2" "$s3" "$s4"
'''
            res = subprocess.run(
                ['bash', '-c', script],
                env={'PATH': f'{bin_dir}:/bin:/usr/bin'},
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertEqual(res.stdout.strip(), 'inactive,active,inactive,not-installed')
            self.assertFalse(init_file.exists())
            self.assertFalse(pid_file.exists())
            rc_ops = log_file.read_text().splitlines()
            self.assertIn('rc-update add pixelcat-naiveproxy default', rc_ops)
            self.assertIn('rc-service pixelcat-naiveproxy start', rc_ops)
            self.assertIn('rc-service pixelcat-naiveproxy restart', rc_ops)
            self.assertIn('rc-service pixelcat-naiveproxy stop', rc_ops)
            self.assertIn('rc-update del pixelcat-naiveproxy default', rc_ops)

    def test_apply_sysctl_file_busybox_and_gnu(self):
        func = extract_function('apply_sysctl_file')
        with tempfile.TemporaryDirectory() as temp:
            tmp = Path(temp)
            bb_bin = tmp / 'bb_bin'
            bb_bin.mkdir()
            bb_log = tmp / 'bb.log'
            make_exe(
                bb_bin / 'sysctl',
                f'#!/bin/sh\nif [ "$1" = "--help" ]; then echo "BusyBox sysctl [-n] [-p FILE]"; exit 0; fi\nprintf "%s\\n" "$*" >> "{bb_log}"\n',
            )
            subprocess.run(
                ['bash', '-c', f'set -Eeuo pipefail\nrun_as_root() {{ "$@"; }}\n{func}\napply_sysctl_file /etc/sysctl.d/99-pixelcat-bbr.conf'],
                env={'PATH': f'{bb_bin}:/bin:/usr/bin'},
                check=True,
            )
            self.assertEqual(bb_log.read_text().strip(), '-p /etc/sysctl.d/99-pixelcat-bbr.conf')

            gnu_bin = tmp / 'gnu_bin'
            gnu_bin.mkdir()
            gnu_log = tmp / 'gnu.log'
            make_exe(
                gnu_bin / 'sysctl',
                f'#!/bin/sh\nif [ "$1" = "--help" ]; then echo "Usage: sysctl [options] --system"; exit 0; fi\nprintf "%s\\n" "$*" >> "{gnu_log}"\n',
            )
            subprocess.run(
                ['bash', '-c', f'set -Eeuo pipefail\nrun_as_root() {{ "$@"; }}\n{func}\napply_sysctl_file /etc/sysctl.d/99-pixelcat-bbr.conf'],
                env={'PATH': f'{gnu_bin}:/bin:/usr/bin'},
                check=True,
            )
            self.assertEqual(gnu_log.read_text().strip(), '--system')

    def test_get_cert_days_left_busybox_date_fallback(self):
        func = extract_function('get_cert_days_left')
        with tempfile.TemporaryDirectory() as temp:
            tmp = Path(temp)
            bin_dir = tmp / 'bin'
            bin_dir.mkdir()
            cert_dir = tmp / 'data' / 'caddy' / 'certificates' / 'acme' / 'proxy.example.com'
            cert_dir.mkdir(parents=True)
            (cert_dir / 'proxy.example.com.crt').write_text('dummy')

            make_exe(bin_dir / 'openssl', '#!/bin/sh\necho "notAfter=Dec 31 23:59:59 2099 GMT"\n')
            make_exe(bin_dir / 'date', '#!/bin/sh\nif [ "$1" = "-d" ]; then exit 1; fi\necho "1800000000"\n')

            script = f'''
set -Eeuo pipefail
DATA_DIR="{tmp / 'data'}"
HY2_DATA_DIR="{tmp / 'hy2'}"
{func}
get_cert_days_left proxy.example.com
'''
            res = subprocess.run(
                ['bash', '-c', script],
                env={'PATH': f'{bin_dir}:/usr/bin:/bin'},
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertGreater(int(res.stdout.strip()), 20000)

    def test_write_hop_scripts_use_posix_sh(self):
        func = extract_function('write_hop_scripts')
        for has_nft in (True, False):
            with self.subTest(has_nft=has_nft), tempfile.TemporaryDirectory() as temp:
                tmp = Path(temp)
                bin_dir = tmp / 'bin'
                bin_dir.mkdir()
                if has_nft:
                    make_exe(bin_dir / 'nft', '#!/bin/sh\nexit 0\n')
                inst_dir = tmp / 'hy2'
                inst_dir.mkdir()

                script = f'''
set -Eeuo pipefail
run_as_root() {{ "$@"; }}
HY2_HOP_IFACE="eth0"
HY2_HOP_RANGE="20000-50000"
HY2_PORT="443"
HY2_INSTALL_DIR="{inst_dir}"
{func}
write_hop_scripts
'''
                subprocess.run(
                    ['bash', '-c', script],
                    env={'PATH': f'{bin_dir}:/bin:/usr/bin'},
                    check=True,
                )
                up_text = (inst_dir / 'hop-up.sh').read_text()
                down_text = (inst_dir / 'hop-down.sh').read_text()
                self.assertTrue(up_text.startswith('#!/bin/sh\n'))
                self.assertTrue(down_text.startswith('#!/bin/sh\n'))
                subprocess.run(['sh', '-n', str(inst_dir / 'hop-up.sh')], check=True)
                subprocess.run(['sh', '-n', str(inst_dir / 'hop-down.sh')], check=True)

    def test_resolve_hy2_cert_paths_supports_xdg_and_local_share_fallback(self):
        func = extract_function('resolve_hy2_cert_paths')
        for rel_base in ('caddy/certificates', '.local/share/caddy/certificates'):
            with self.subTest(rel_base=rel_base), tempfile.TemporaryDirectory() as temp:
                tmp = Path(temp)
                cert_dir = tmp / 'data' / rel_base / 'acme' / 'ard.dht.ai'
                cert_dir.mkdir(parents=True)
                crt = cert_dir / 'ard.dht.ai.crt'
                key = cert_dir / 'ard.dht.ai.key'
                crt.write_text('cert')
                key.write_text('key')

                script = f'''
set -Eeuo pipefail
run_as_root() {{ "$@"; }}
DATA_DIR="{tmp / 'data'}"
HY2_DOMAIN="ard.dht.ai"
{func}
resolve_hy2_cert_paths
printf '%s|%s|%s\\n' "$HY2_USE_ACME" "$HY2_CERT_FILE" "$HY2_KEY_FILE"
'''
                res = subprocess.run(
                    ['bash', '-c', script],
                    check=True,
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(res.stdout.strip(), f'false|{crt}|{key}')


if __name__ == '__main__':
    unittest.main()
