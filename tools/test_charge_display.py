"""Check the exact display call sites and model IEEE-754 input from UIDevice.
BatteryMonitor DEBUG also exercises the real Swift implementation. This does
not model ActivityKit delivery or compare the system's separate status icon.
"""
from pathlib import Path
import math
import random
import struct
import sys
import unittest

repo = Path(sys.argv.pop(1)) if len(sys.argv) == 2 else Path(__file__).resolve().parents[1]


def float32(value):
    return struct.unpack("!f", struct.pack("!f", value))[0]


def float32_steps(value, steps):
    bits = struct.unpack("!I", struct.pack("!f", value))[0]
    return struct.unpack("!f", struct.pack("!I", bits + steps))[0]


def old_round(value):
    return math.floor(value * 100 + 0.5)


def display(value):
    if not math.isfinite(value):
        return 0
    bounded = min(max(value, 0), 1)
    percent = bounded * 100
    whole = int(percent)
    halfway = (whole + 0.5) / 100
    if bounded in (halfway, float32(halfway)):
        return whole + 1
    return old_round(bounded)


class ChargeLabelTests(unittest.TestCase):
    def test_widened_float_half_only(self):
        self.assertEqual(old_round(float32(0.755)), 75)
        self.assertEqual(display(float32(0.755)), 76)
        for whole in range(101):
            self.assertEqual(display(float32(whole / 100)), whole)
        for whole in range(100):
            midpoint = (whole + 0.5) / 100
            self.assertEqual(display(float32_steps(midpoint, -1)), whole)
            self.assertEqual(display(float32(midpoint)), whole + 1)
            self.assertEqual(display(float32_steps(midpoint, 1)), whole + 1)
            self.assertEqual(display(midpoint), whole + 1)

    def test_no_general_bias_or_bad_input_trap(self):
        rng = random.Random(40)
        for x in (float32(rng.random()) for _ in range(10_000)):
            self.assertEqual(display(x), old_round(x))
        self.assertEqual(display(float32(0.75)), 75)
        self.assertEqual(display(-1), 0)
        self.assertEqual(display(1.0001), 100)
        self.assertEqual(display(math.nan), 0)

    def test_every_charging_text_uses_the_display_only_helper(self):
        src = (repo / "Shared/ChargeMath.swift").read_text()
        helper = src.partition("static func displayPercent(_ level: Double) -> Int {")[2].partition("static func timeText")[0]
        for invariant in ("let halfway = (Double(whole) + 0.5) / 100",
                          "bounded == halfway || bounded == Double(Float(halfway))",
                          "return Int(percent.rounded())"):
            self.assertIn(invariant, helper)
        self.assertIn("let full = charging && lvl >= 0.995", src)
        self.assertNotIn("displayPercent", src.partition("static func displayPercent")[0])
        for file, count in {"Shared/ChargeLiveFaces.swift": 1, "App/Charge/ChargeView.swift": 3, "App/Charge/ChargeStyles.swift": 8}.items():
            self.assertEqual((repo / file).read_text().count("ChargeMath.displayPercent("), count)


if __name__ == "__main__":
    unittest.main()
