#!/usr/bin/env python3
"""The icon builder lives with the shell (shell/icons/build.py), which runs it
again whenever the accent changes. This rebuilds the default theme here."""
import os
import runpy
import sys

here = os.path.dirname(os.path.abspath(__file__))
sys.argv[0] = os.path.join(here, "..", "..", "shell", "icons", "build.py")
runpy.run_path(sys.argv[0], run_name="__main__")
