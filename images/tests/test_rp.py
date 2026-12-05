"""Unit tests for the Research Computing Portal administration tool (run during the image build)."""
import importlib.machinery, importlib.util, json, os, subprocess, tempfile, unittest
from unittest import mock

loader = importlib.machinery.SourceFileLoader("rp", os.environ.get("RP_TOOL", "/usr/local/bin/rp"))
spec = importlib.util.spec_from_loader("rp", loader)
rp = importlib.util.module_from_spec(spec)
loader.exec_module(rp)

USER_MAP = os.environ.get("RP_USER_MAP", "/usr/local/sbin/rp-user-map")


class Names(unittest.TestCase):
    def test_student_id(self):
        self.assertEqual(rp.username_for("2024-B021-10123"), "u2024-b021-10123")

    def test_staff_id(self):
        self.assertEqual(rp.username_for("GNamuli"), "gnamuli")

    def test_odd_characters_are_replaced(self):
        self.assertEqual(rp.username_for("a b/c"), "a-b-c")

    def test_length_limit(self):
        self.assertLessEqual(len(rp.username_for("x" * 80)), 32)

    def test_password_is_readable(self):
        pw = rp.new_password()
        self.assertRegex(pw, r"^[a-z2-9]{4}-[a-z2-9]{4}-[a-z2-9]{4}$")
        self.assertFalse(set(pw) & set("01ilo"))


class Files(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        d = self.tmp.name
        self.patches = [mock.patch.object(rp, "ACC", d), mock.patch.object(rp, "DEX", os.path.join(d, "dex", "config.json")),
                        mock.patch.object(rp.subprocess, "run")]
        for p in self.patches:
            p.start()
        os.environ.update(PORTAL_HOST="research.example.ac.ug", OIDC_CLIENT_SECRET="s3cret",
                          INSTITUTION_NAME="Example University", LOCAL_PASSWORDS="true", SSO_ISSUER="")
        self.users = {
            "u2024-b021-10123": {"role": "student", "name": "Achieng Sarah", "email": "2024-b021-10123@example.ac.ug",
                                 "uid": 20100, "hash": "$2b$10$abc"},
            "gnamuli": {"role": "staff", "name": "Dr: Grace", "email": "gnamuli@example.ac.ug", "uid": 20101, "hash": ""},
        }
        self.projects = {"genomics": {"gid": 21000, "members": ["gnamuli", "u2024-b021-10123"], "shares": 10}}

    def tearDown(self):
        for p in self.patches:
            p.stop()
        self.tmp.cleanup()

    def read(self, name):
        with open(os.path.join(self.tmp.name, name)) as f:
            return f.read()

    def test_linux_files(self):
        rp.write_linux_files(self.users, self.projects)
        passwd = self.read("passwd")
        self.assertIn("u2024-b021-10123:x:20100:20000:Achieng Sarah:/home/u2024-b021-10123:/bin/bash", passwd)
        self.assertIn("gnamuli:x:20101:20001:Dr  Grace:", passwd)        # no ':' inside a field
        group = self.read("group")
        self.assertIn("students:x:20000:u2024-b021-10123", group)
        self.assertIn("genomics:x:21000:gnamuli,u2024-b021-10123", group)
        shadow = self.read("shadow")
        self.assertIn("gnamuli:*:", shadow)                               # '*' = no password, but not locked
        self.assertEqual(os.stat(os.path.join(self.tmp.name, "shadow")).st_mode & 0o777, 0o600)

    def test_dex_local_passwords(self):
        with mock.patch.object(rp, "write_dex_theme"):
            rp.write_dex(self.users)
        cfg = json.loads(self.read("dex/config.json"))
        self.assertEqual(cfg["issuer"], "https://research.example.ac.ug/dex")
        self.assertEqual(cfg["staticClients"][0]["redirectURIs"], ["https://research.example.ac.ug/oidc"])
        self.assertTrue(cfg["enablePasswordDB"])
        self.assertEqual([p["username"] for p in cfg["staticPasswords"]], ["u2024-b021-10123"])  # no hash, no entry
        self.assertEqual(cfg["connectors"], [])

    def test_dex_sso_only(self):
        os.environ.update(SSO_ISSUER="https://idp.example.ac.ug/realms/umu", SSO_CLIENT_ID="rp", SSO_CLIENT_SECRET="x",
                          LOCAL_PASSWORDS="false")
        with mock.patch.object(rp, "write_dex_theme"):
            rp.write_dex(self.users)
        cfg = json.loads(self.read("dex/config.json"))
        self.assertFalse(cfg["enablePasswordDB"])
        self.assertEqual(cfg["staticPasswords"], [])
        self.assertEqual(cfg["connectors"][0]["config"]["redirectURI"], "https://research.example.ac.ug/dex/callback")
        self.assertNotIn("passwordConnector", cfg["oauth2"])

    def test_brand_colour_is_validated(self):
        os.environ["BRAND_COLOUR"] = "red;}"
        self.assertEqual(rp.brand_colour(), "#1d4f91")
        os.environ["BRAND_COLOUR"] = "#AA3300"
        self.assertEqual(rp.brand_colour(), "#AA3300")

    def test_png_is_valid(self):
        png = rp.solid_png([29, 79, 145])
        self.assertTrue(png.startswith(b"\x89PNG\r\n\x1a\n"))

    def test_people_list(self):
        p = os.path.join(self.tmp.name, "ids.txt")
        with open(p, "w") as f:
            f.write("# class list\n2024-B021-10123, Achieng Sarah\n\nbad id!\ngnamuli\n")
        self.assertEqual(rp.read_people(p), [("2024-B021-10123", "Achieng Sarah"), ("gnamuli", "")])


@unittest.skipUnless(os.path.exists(USER_MAP), "rp-user-map not installed here")
class UserMap(unittest.TestCase):
    """The portal's sign-in mapping (e-mail -> account); Open OnDemand passes the address URL-escaped."""
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()

    def tearDown(self):
        self.tmp.cleanup()

    def run_map(self, arg):
        r = subprocess.run([USER_MAP, arg], capture_output=True, text=True)
        return r.returncode, r.stdout.strip()

    def test_foreign_domain_is_refused(self):
        with open("/etc/rp/domain", "w") as f:
            f.write("example.ac.ug\n")
        self.assertEqual(self.run_map("root%40evil.com")[0], 1)
        self.assertEqual(self.run_map("root%40example.ac.ug.evil.com")[0], 1)

    def test_unknown_account_is_refused(self):
        with open("/etc/rp/domain", "w") as f:
            f.write("example.ac.ug\n")
        self.assertEqual(self.run_map("nobody-here%40example.ac.ug")[0], 1)

    def test_existing_account(self):
        with open("/etc/rp/domain", "w") as f:
            f.write("example.ac.ug\n")
        subprocess.run(["useradd", "-M", "u2024-b021-99999"], check=True)
        self.assertEqual(self.run_map("2024-B021-99999%40Example.ac.ug"), (0, "u2024-b021-99999"))
        self.assertEqual(self.run_map("2024-b021-99999@example.ac.ug"), (0, "u2024-b021-99999"))

    def test_quotes_cannot_break_out(self):
        with open("/etc/rp/domain", "w") as f:
            f.write("example.ac.ug\n")
        self.assertEqual(self.run_map("a%27%3Bid%3B%27%40example.ac.ug")[0], 1)


if __name__ == "__main__":
    unittest.main()
