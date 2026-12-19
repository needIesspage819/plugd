# Charging verification

## Native simulator
The normal app entry and battery shortcut reach Charge. With Live Activities disabled, scroll to Lock Screen → Live Activity icon, check Theme object, Bolt, Plug, and Battery, and choose Plug. Verify the accessible selection and inline icon preview persist after quitting and reopening. This does **not** emulate a cable, claim a new Live Activity was displayed, or change the system battery status.

Do not use `simctl status_bar override` as battery telemetry: it only changes the appearance of the Simulator status bar.

## Physical iPhone 18 Pro Max
1. Update over the existing install and note the iOS version and app build. Clear duplicate old Plugd Lock Screen cards by swiping them away if present. Confirm there's no second charger automation that starts the same Plugd card.
2. With Live Activity timer on, plug in once and foreground Plugd. On the Lock Screen count Plugd charging cards, then expand the Island. There should be one Plugd session, not an old and new card together. Ignore Apple's separate battery glyph; do not remove any unrelated activity.
3. Unplug, then reconnect within about five seconds. Inspect the Lock Screen after each transition. Expect zero active Plugd charging cards while unplugged and one after reconnect. Repeat twice, including one theme switch close to unplugging. No older-looking card or interval should return late.
4. With a session running, change only the Plugd Live Activity icon to Plug. The artwork **inside the Lock Screen card** should change; the system's Plugd badge and minimal/compact Island layout stay system-managed. The percentage, estimate, and existing session should not restart or duplicate when changing this option. Verify its selection after quitting and reopening.
5. Compare iOS Settings → Battery, the Plugd Charge screen, and the Island during a real 1% increase. Record timestamps and whether the app was foregrounded. Compare on the next reported sample, not milliseconds apart. Opening Plugd should pick up the newest available measurement; iOS may pause local updates while the app sleeps, and its notification cadence is at most once per minute. No fabricated `+1` or ETA-derived percentage is acceptable.
6. Turn off Live Activity timer while connected. Expect no Plugd card. Re-enable while connected: at most one. Lock and unlock; the selected option and true battery reading must remain consistent.
7. Verify ordinary in-app charging screen close and any pre-existing charger automation remain usable. Distinguish setup/automation permissions from the charging card renderer; the simulator cannot certify this step.
