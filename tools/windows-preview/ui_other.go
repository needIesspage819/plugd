//go:build !windows

package main

import (
	"errors"
	"fmt"
	"os"
)

func showFatal(err error) { fmt.Fprintln(os.Stderr, err) }

func runWindow(_ []profile, _ []evidence, _ string) error {
	return errors.New("the desktop window runs on Windows; use --self-test here")
}
