"""Unit tests for the Research Computing Portal administration tool (run during the image build)."""
import importlib.machinery, importlib.util, json, os, subprocess, tempfile, types, unittest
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
        self.assertIn("gnamuli gnamuli@example.ac.ug", self.read("emails"))   # for job e-mails

    def test_admin_group(self):
        self.users["gnamuli"]["admin"] = True
        rp.write_linux_files(self.users, self.projects)
        self.assertIn("rp-admins:x:20002:gnamuli", self.read("group"))

    def test_demo_only_on_test_hosts(self):
        for host in ("localhost", "127.0.0.1", "portal.test", "lab.local"):
            self.assertTrue(rp.is_test_host(host), host)
        for host in ("research.umu.ac.ug", "localhost.umu.ac.ug", "10.10.4.12"):
            self.assertFalse(rp.is_test_host(host), host)
        os.environ["PORTAL_HOST"], os.environ["ACCOUNT_EMAIL_DOMAIN"] = "research.example.ac.ug", "example.ac.ug"
        with self.assertRaises(SystemExit):
            rp.cmd_demo(types.SimpleNamespace(action="add", force=False))

    def test_quotas(self):
        os.environ.update(HOME_QUOTA_GB_STUDENT="20", HOME_QUOTA_GB_STAFF="100", PROJECT_QUOTA_GB="0")
        self.assertEqual(rp.quota_mb("home", "x", {"role": "student"}), 20480)
        self.assertEqual(rp.quota_mb("home", "x", {"role": "staff", "quota_gb": 5}), 5120)
        self.assertEqual(rp.quota_mb("project", "p", {}), 0)
        entries = {"a": {"used_mb": 23000, "quota_mb": 20480}, "b": {"used_mb": 21000, "quota_mb": 20480},
                   "c": {"used_mb": 99999, "quota_mb": 0}}
        self.assertEqual(rp.over_quota(entries, 110), ["a"])
        self.assertEqual(rp.over_quota(entries, 100), ["a", "b"])

    def test_usage_summary(self):
        import datetime as dt
        today = dt.date(2026, 12, 6)
        rows = [{"User": "u1", "Account": "students", "State": "COMPLETED", "Submit": "2026-12-05T10:00:00",
                 "Start": "2026-12-05T10:10:00", "ElapsedRaw": "3600", "AllocCPUS": "4", "TotalCPU": "02:00:00",
                 "JobName": "fit.sh"},
                {"User": "u1", "Account": "students", "State": "CANCELLED", "Submit": "2026-12-06T09:00:00",
                 "Start": "2026-12-06T09:00:00", "ElapsedRaw": "1800", "AllocCPUS": "2", "TotalCPU": "",
                 "JobName": "sys/dashboard/sys/rp_jupyter"}]
        r = rp.summarise_jobs(rows, today)
        self.assertEqual(r["users"]["u1"]["cpu_hours"], 5.0)
        self.assertEqual(r["users"]["u1"]["efficiency"], 50)        # 2 CPU-hours used of 4 reserved
        self.assertEqual(r["batch_cpu_hours"], 4.0)
        self.assertEqual(r["interactive_cpu_hours"], 1.0)
        self.assertEqual(r["daily_cpu_hours"]["2026-12-05"], 4.0)
        self.assertEqual(len(r["daily_cpu_hours"]), 30)

    def test_extra_nodes(self):
        args = lambda **k: types.SimpleNamespace(**{"action": "add", "name": "node2", "address": "10.10.4.12", "cpus": 32,
                                        "memory_gb": 120, "gpus": 2, **k})
        rp.cmd_node(args())
        nodes = json.loads(self.read("nodes.json"))
        self.assertEqual(nodes["node2"]["memory_mb"], 122880)
        self.assertIn("node2 10.10.4.12", self.read("nodes.tsv"))
        for bad in (dict(name="node1"), dict(name="gpu7"), dict(name="node3", address="10.0.0.1; rm -rf /")):
            with self.assertRaises(SystemExit):
                rp.cmd_node(args(**bad))
        rp.cmd_node(args(action="remove"))
        self.assertEqual(json.loads(self.read("nodes.json")), {})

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


mail_loader = importlib.machinery.SourceFileLoader("rpmail", os.environ.get("RP_MAIL", "/usr/local/sbin/rp-mail"))
mail_spec = importlib.util.spec_from_loader("rpmail", mail_loader)
rpmail = importlib.util.module_from_spec(mail_spec)
mail_loader.exec_module(rpmail)


class JobEmails(unittest.TestCase):
    def job(self, **k):
        j = {"JobID": "42", "JobName": "fit-model", "State": "COMPLETED", "ExitCode": "0:0", "CPUs": 8,
             "Elapsed_s": 3600, "TotalCPU_s": 3600 * 7.5, "Timelimit_s": 4 * 3600, "ReqMem_MiB": 16384,
             "MaxRSS_MiB": 12000, "Account": "genomics", "Partition": "batch"}
        j.update(k)
        return j

    def test_slurm_units(self):
        self.assertEqual(rpmail.seconds("1-02:03:04"), 93784)
        self.assertEqual(rpmail.seconds("05:30.250"), 330)
        self.assertEqual(rpmail.seconds("UNLIMITED"), 0)
        self.assertAlmostEqual(rpmail.mebibytes("2G"), 2048)
        self.assertAlmostEqual(rpmail.mebibytes("1536K"), 1.5)

    def test_well_sized_job(self):
        self.assertEqual(rpmail.advice(self.job()), ["Well sized: the job used its CPUs and memory sensibly."])

    def test_unused_cores_and_memory(self):
        tips = " ".join(rpmail.advice(self.job(TotalCPU_s=3600 * 1.1, MaxRSS_MiB=2000)))
        self.assertIn("--cpus-per-task=2", tips)
        self.assertIn("--mem=3G", tips)

    def test_out_of_memory(self):
        tips = " ".join(rpmail.advice(self.job(State="OUT_OF_MEMORY", MaxRSS_MiB=16384)))
        self.assertIn("ran out of memory", tips)
        self.assertIn("--mem=24G", tips)

    def test_timeout_and_message(self):
        subject, text = rpmail.compose({"PORTAL_HOST": "research.example.ac.ug", "INSTITUTION_NAME": "Example U"},
                                       self.job(State="TIMEOUT", Elapsed_s=4 * 3600), "", "Time limit reached")
        self.assertEqual(subject, "Job 42 (fit-model) reached its time limit after 4:00:00")
        self.assertIn("time limit (4:00:00)", text)
        self.assertIn("https://research.example.ac.ug/pun/sys/dashboard/activejobs", text)

    def test_failed_and_started(self):
        subject, text = rpmail.compose({}, self.job(State="FAILED", ExitCode="1:0", Elapsed_s=0, TotalCPU_s=0), "", "Failed")
        self.assertEqual(subject, "Job 42 (fit-model) failed after 0:00:00")
        self.assertIn("exit code 1:0", text)
        self.assertIn("slurm-42.out", text)
        subject, _ = rpmail.compose({}, self.job(State="RUNNING", NodeList="node2"), "", "Began")
        self.assertEqual(subject, "Job 42 (fit-model) has started")

    def test_recipient(self):
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write("gnamuli gnamuli@example.ac.ug\n")
        with mock.patch.object(rpmail, "EMAILS", f.name):
            self.assertEqual(rpmail.recipient_address("gnamuli", "gnamuli"), "gnamuli@example.ac.ug")
            self.assertEqual(rpmail.recipient_address("me@other.org", "gnamuli"), "me@other.org")
            self.assertEqual(rpmail.recipient_address("nobody", "nobody"), "")
        os.unlink(f.name)


reg_loader = importlib.machinery.SourceFileLoader("rpreg", os.environ.get("RP_REGISTER", "/usr/local/sbin/rp-register"))
reg_spec = importlib.util.spec_from_loader("rpreg", reg_loader)
reg = importlib.util.module_from_spec(reg_spec)
reg_loader.exec_module(reg)


class AccountRequests(unittest.TestCase):
    good = {"role": "student", "ident": "2024-B021-10999", "name": "Mukasa  John", "dept": "Agriculture",
            "reason": "GIS course", "consent": "yes"}

    def test_valid_request(self):
        req, err = reg.validate(dict(self.good))
        self.assertEqual(err, "")
        self.assertEqual(req["name"], "Mukasa John")            # spaces tidied

    def test_same_username_rule_as_rp(self):
        for ident in ("2024-B021-10999", "GNamuli", "a.b_c"):
            self.assertEqual(reg.username_for(ident), rp.username_for(ident))

    def test_refused_inputs(self):
        for change in ({"role": "admin"}, {"ident": "x"}, {"ident": "me@umu.ac.ug"}, {"ident": "../etc"},
                       {"name": "<script>"}, {"name": ""}, {"dept": ""}, {"reason": "x" * 601}, {"consent": ""}):
            req, err = reg.validate(dict(self.good, **change))
            self.assertIsNone(req, change)
            self.assertTrue(err)

    def test_form_escapes_values(self):
        page = reg.form_page({"ident": '"><b>x', "name": "<i>"}, "Problem")
        self.assertNotIn("<b>x", page)
        self.assertNotIn("<i>", page)
        self.assertIn("Problem", page)


class SessionSettings(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.p = mock.patch.object(rp, "ACC", self.tmp.name)
        self.p.start()

    def tearDown(self):
        self.p.stop()
        self.tmp.cleanup()
        for k in ("CAMPUS_AI_URL", "CAMPUS_AI_KEY", "CAMPUS_AI_MODEL"):
            os.environ.pop(k, None)

    def read(self):
        with open(os.path.join(self.tmp.name, "session-env")) as f:
            return dict(l.strip().split("=", 1) for l in f if "=" in l and not l.startswith("#"))

    def test_modules_without_ai(self):
        rp.write_session_env()
        env = self.read()
        self.assertIn("/software/modulefiles", env["MODULEPATH"])
        self.assertNotIn("OPENAI_BASE_URL", env)

    def test_campus_ai(self):
        os.environ.update(CAMPUS_AI_URL="https://ai.example.ac.ug/api/", CAMPUS_AI_KEY="sk-1 2",
                          CAMPUS_AI_MODEL="llama3.1:8b; rm -rf")
        rp.write_session_env()
        env = self.read()
        self.assertEqual(env["OPENAI_BASE_URL"], "https://ai.example.ac.ug/api")
        self.assertEqual(env["OPENAI_API_KEY"], "sk-12")              # no spaces reach the job environment
        self.assertEqual(env["CAMPUS_AI_MODEL"], "llama3.1:8brm-rf")   # only model-name characters

    def test_bad_address_refused(self):
        os.environ["CAMPUS_AI_URL"] = "ai.example.ac.ug; echo"
        with self.assertRaises(SystemExit):
            rp.write_session_env()
