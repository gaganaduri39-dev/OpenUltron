"""The desktop launcher starts OmniRoute only when Ultron is configured to use it."""

from __future__ import annotations

import pytest

ultron_desktop = pytest.importorskip("ultron.ultron_desktop")


@pytest.mark.parametrize(
    ("url", "expected"),
    [
        (None, True),
        ("http://127.0.0.1:20128", True),
        ("http://localhost:20128/", True),
        ("http://127.0.0.1:4000", False),
        ("http://router.example:20128", False),
        ("https://api.example.com/201280", False),
    ],
)
def test_uses_local_omniroute(monkeypatch, url, expected):
    if url is None:
        monkeypatch.delenv("OMNIROUTE_URL", raising=False)
    else:
        monkeypatch.setenv("OMNIROUTE_URL", url)
    assert ultron_desktop._uses_local_omniroute() is expected


def _fake_services(monkeypatch, tmp_path, omni_installed: bool):
    """Ultron's own server is up; nothing ever listens on OmniRoute's port."""
    started: list[list[str]] = []
    appdata = tmp_path / "appdata"
    (appdata / "npm").mkdir(parents=True)
    if omni_installed:
        (appdata / "npm" / "omniroute.cmd").write_text("")
    monkeypatch.setenv("APPDATA", str(appdata))
    monkeypatch.delenv("OMNIROUTE_URL", raising=False)
    monkeypatch.setattr(ultron_desktop, "HOME_DIR", tmp_path)
    monkeypatch.setattr(ultron_desktop, "_api_port", lambda: 8000)
    monkeypatch.setattr(ultron_desktop, "_pick_port", lambda *a: 5173)
    monkeypatch.setattr(ultron_desktop, "_is_hud", lambda port: True)
    monkeypatch.setattr(ultron_desktop, "_port_open", lambda port: port != 20128)
    monkeypatch.setattr(
        ultron_desktop.subprocess, "Popen", lambda cmd, **kw: started.append(cmd)
    )
    sleeps: list[float] = []
    monkeypatch.setattr(ultron_desktop.time, "sleep", sleeps.append)
    return started, sleeps


def test_direct_provider_does_not_wait_for_omniroute(monkeypatch, tmp_path):
    started, sleeps = _fake_services(monkeypatch, tmp_path, omni_installed=True)
    monkeypatch.setenv("ULTRON_PROVIDER", "nvidia")
    ultron_desktop.ensure_services()
    assert not any("omniroute" in str(c[0]) for c in started)
    assert sleeps == []


def test_missing_omniroute_is_skipped_not_awaited(monkeypatch, tmp_path):
    started, sleeps = _fake_services(monkeypatch, tmp_path, omni_installed=False)
    monkeypatch.delenv("ULTRON_PROVIDER", raising=False)
    ultron_desktop.ensure_services()
    assert not any("omniroute" in str(c[0]) for c in started)
    assert sleeps == []


def test_installed_omniroute_is_started_and_awaited(monkeypatch, tmp_path):
    started, sleeps = _fake_services(monkeypatch, tmp_path, omni_installed=True)
    monkeypatch.delenv("ULTRON_PROVIDER", raising=False)
    ultron_desktop.ensure_services()
    assert any("omniroute" in str(c[0]) for c in started)
    assert len(sleeps) == 180  # it never came up, so the launcher waited it out
