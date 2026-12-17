"""Read-only checks for doctor ai. Only emit labels and safe diagnostics."""
import ast
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

HOME = Path.home()
CONFIG = HOME / ".config"
LOCAL = CONFIG / "agents/doctor.local.json"


def report(status, label, detail):
    print(status, label, detail, sep="\t")


def check(condition, label, problem):
    report("ok" if condition else "warn", label, "verified" if condition else problem)


def run(*args):
    return subprocess.run(args, capture_output=True, text=True, timeout=15)


def protections():
    if not (HOME / ".dotfiles").is_dir():
        report("note", "dotfiles ignores", "no bare dotfiles repo")
        return
    names = ["codex/archived_sessions/probe.jsonl.zst", "codex/sessions/probe.jsonl",
             "codex/slash_command_usage.json", "codex/auth.json", "codex/config.toml",
             "codex/local.md", "codex/rules/default.rules", "claude/work-settings.json",
             "agents/local.md", "agents/doctor.local.json", "fish/secrets.fish"]
    git = ["git", "--git-dir=" + str(HOME / ".dotfiles"), "--work-tree=" + str(HOME),
           "-C", str(HOME)]
    for name in names:
        if run(*git, "check-ignore", "-q", "--", ".config/" + name).returncode:
            report("warn", "dotfiles ignores", "tracked or unprotected " + name)
    tracked = run(*git, "ls-files", "--", ".config/codex/archived_sessions", ".config/codex/sessions")
    check(tracked.returncode == 0 and not tracked.stdout, "session tracking", "check dotfiles index")

    # Search tracked files only. Report filenames without exposing matching text.
    shared = [".config/" + name for name in ("agents", "claude", "codex", "AI-SETUP.md")]
    matches = run(*git, "grep", "-IlE", "-e", re.escape(str(HOME)) + "/",
                  "-e", r"/(Users|home)/[[:alnum:]_.-]+/[.](config|codex|claude|dotfiles)",
                  "-e", r"(^|[^[:alnum:]])[A-Z]{2,10}-[0-9]{3,}([^[:alnum:]]|$)",
                  "--", *shared)
    check(matches.returncode == 1, "agent portability",
          "review home paths or ticket IDs in " + ", ".join(matches.stdout.splitlines())
          if matches.returncode == 0 else "could not scan shared files")


def approvals():
    path = CONFIG / "codex/rules/default.rules"
    if not path.is_file():
        return
    broad = {("git", "reset"), ("gh", "api"), ("docker", "exec")}
    shells = {"bash", "zsh", "sh", "fish", "python", "python3", "node"}
    hits = []
    for item in ast.walk(ast.parse(path.read_text())):
        if not isinstance(item, ast.Call) or getattr(item.func, "id", "") != "prefix_rule":
            continue
        opts = {kw.arg: kw.value for kw in item.keywords}
        if getattr(opts.get("decision"), "value", None) != "allow":
            continue
        pattern = ast.literal_eval(opts["pattern"])
        if not pattern or not isinstance(pattern[0], str):
            continue
        cmd = [Path(pattern[0]).name, *pattern[1:]]
        if (len(cmd) == 1 and cmd[0] in shells) or any(cmd == list(pair) for pair in broad):
            hits.append(str(item.lineno))
    check(not hits, "Codex approvals", "review default.rules lines " + ", ".join(hits))


def guidance():
    shared = CONFIG / "agents/health-check.md"
    for tool in ("claude", "codex"):
        skill = CONFIG / tool / "skills/health-check/SKILL.md"
        check(shared.is_file() and skill.is_file() and "agents/health-check.md" in skill.read_text(),
              tool + " health", "check shared procedure and skill")
    links = {".config/codex/AGENTS.md": ".config/agents/AGENTS.md"}
    if (CONFIG / "agents/local.md").exists():
        links[".config/claude/rules/machine-local.md"] = ".config/agents/local.md"
    local = json.loads(LOCAL.read_text()) if LOCAL.exists() else {}
    links.update(local.get("links", {}))
    for name, target in links.items():
        path = HOME / name
        check(path.is_symlink() and path.is_file() and path.resolve() == (HOME / target).resolve(),
              name, "missing or incorrect symlink")
    if not local:
        if (CONFIG / "agents/local.md").exists():
            report("note", "machine checks", "doctor.local.json absent, skipping workspace checks")
        return
    root = HOME / local["artifacts"]
    repo = HOME / local["repo"]
    check(root.is_dir() and repo.is_dir() and repo.resolve() not in root.resolve().parents
          and root.resolve() != repo.resolve(), "artifact root", "verify external directory")
    if repo.is_dir():
        files = run("git", "-C", str(repo), "ls-files", "--others", "--", ".features")
        check(files.returncode == 0 and not files.stdout and not (repo / ".features").is_symlink(),
              "artifact placement", "check for local artifacts in checkout")
    for name in local["guides"]:
        path = HOME / name
        text = path.read_text() if path.is_file() else ""
        check("~/" + local["artifacts"] + "/" in text, name, "external artifact mapping missing")
        for old in local["retired"]:
            if re.search(r"(?<![\w.-])" + re.escape(old) + r"(?![\w.-])", text):
                report("warn", name, "retired command " + old)


def jira():
    if not shutil.which("acli"):
        report("note", "Jira CLI", "optional, skipped")
        return
    result = run("acli", "jira", "auth", "status")
    message = (result.stdout + result.stderr).lower()
    if result.returncode == 0:
        report("ok", "Jira CLI", "authenticated")
    elif any(word in message for word in ("keychain", "keyring", "operation not permitted", "interaction is not allowed")):
        report("warn", "Jira CLI", "verify credential store access in a host terminal")
    elif any(word in message for word in ("unauthorized", "401", "auth login", "invalid_grant")):
        if os.environ.get("CODEX_SANDBOX"):
            report("note", "Jira CLI", "sandbox returned unauthorized, verify acli jira auth status on host")
        else:
            report("warn", "Jira CLI", "unauthorized, run acli jira auth login --web and select site")
    else:
        report("warn", "Jira CLI", "check connectivity and acli jira auth status")


if __name__ == "__main__":
    for probe in (protections, approvals, guidance, jira):
        try:
            probe()
        except (OSError, ValueError, SyntaxError, KeyError, TypeError, subprocess.TimeoutExpired):
            report("warn", probe.__name__, "check incomplete, inspect local configuration or command availability")
