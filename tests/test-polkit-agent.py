"""Run under xvfb-run with GDK_BACKEND=x11. Never register or invoke PAM."""
import os
from pathlib import Path
import runpy
from unittest.mock import patch

agent_path = Path(__file__).resolve().parents[1] / "desktop/platforms/linux/.local/bin/triton-polkit-agent"
module = runpy.run_path(str(agent_path), run_name="triton_agent")
Gio, GLib, Gtk, Polkit = (module[k] for k in ("Gio", "GLib", "Gtk", "Polkit"))
assert module["visible_command"]("abc\u202edef") == r"abc\u202edef"
module["setup"]()
agent = module["Agent"]()
results = []


def done(source, task, *_):
    try:
        results.append(source.initiate_authentication_finish(task))
    except GLib.Error as error:
        assert error.matches(Polkit.Error.quark(), Polkit.Error.CANCELLED)
        results.append(False)


def drain():
    while GLib.MainContext.default().iteration(False):
        pass


def begin(command=None):
    cancel = Gio.Cancellable()
    details = Polkit.Details.new()
    if command:
        details.insert("command_line", command)
    agent.initiate_authentication("example.action", "Allow this action?", "", details, "fake",
                                  [Polkit.UnixUser.new(os.getuid())], cancel, done)
    drain()
    return cancel


with patch.object(module["PolkitAgent"].Session, "new") as new:
    command = "/usr/bin/example <b>test</b> " + "x" * 4096
    cancel = begin(command)
    dialog = agent.dialog
    review = dialog.scroll.get_child().get_child()
    assert review.get_last_child().get_text() == command
    assert dialog.get_width() <= 550
    assert dialog.scroll.get_vadjustment().get_upper() > 245
    dialog.request(dialog.session, "Password:", False)
    assert isinstance(dialog.field, Gtk.PasswordEntry)
    dialog.field.set_text("dummy")
    dialog.submit()
    dialog.submit()
    new.return_value.response.assert_called_once_with("dummy")
    assert not dialog.field.get_text()
    dialog.completed(dialog.session, False)
    assert dialog.status.get_visible()
    dialog.request(dialog.session, "Token:", True)
    assert isinstance(dialog.field, Gtk.Entry)
    cancel.cancel()
    drain()
    assert results == [False] and agent.dialog is None
    begin()
    agent.dialog.completed(agent.dialog.session, True)
    drain()
    assert results == [False, True] and agent.dialog is None
