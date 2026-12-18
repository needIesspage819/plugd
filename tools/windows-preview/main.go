package main

import (
	"bytes"
	"crypto/sha256"
	"embed"
	"encoding/json"
	"errors"
	"fmt"
	"image"
	"image/color"
	"image/draw"
	"image/jpeg"
	"image/png"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
)

//go:embed profiles.json evidence/*
var bundled embed.FS

type profile struct {
	Name   string
	Width  int
	Height int
	Cutout string
}

type evidence struct {
	File          string
	Device        string
	Theme         string
	View          string
	Commit        string
	Run           string
	Width, Height int
	SHA256        string
	OS, Scope     string
}

func (e evidence) title() string { return e.Theme + "  /  " + e.View }

func readAssets() ([]profile, []evidence, error) {
	var profiles []profile
	body, err := bundled.ReadFile("profiles.json")
	if err != nil {
		return nil, nil, err
	}
	if err = json.Unmarshal(body, &profiles); err != nil {
		return nil, nil, err
	}
	if len(profiles) == 0 {
		return nil, nil, errors.New("no frames configured")
	}
	for _, p := range profiles {
		if p.Name == "" || p.Width <= 0 || p.Height <= 0 {
			return nil, nil, fmt.Errorf("invalid frame %q", p.Name)
		}
	}
	var captures []evidence
	body, err = bundled.ReadFile("evidence/manifest.json")
	if err != nil {
		return nil, nil, err
	}
	if err = json.Unmarshal(body, &captures); err != nil {
		return nil, nil, err
	}
	for _, c := range captures {
		extension := filepath.Ext(c.File)
		if !fs.ValidPath(c.File) || (extension != ".png" && extension != ".jpg" && extension != ".jpeg") || c.Device == "" || c.Theme == "" || c.View == "" {
			return nil, nil, fmt.Errorf("invalid capture entry %q", c.File)
		}
	}
	return profiles, captures, nil
}

type raster struct {
	width  int
	height int
	pixels []byte // top-down BGRX, for a GDI DIB
}

func readRaster(r io.Reader) (raster, error) {
	const byteLimit = 40 << 20
	const pixelLimit = 24_000_000
	data, err := io.ReadAll(io.LimitReader(r, byteLimit+1))
	if err != nil {
		return raster{}, err
	}
	if len(data) > byteLimit {
		return raster{}, errors.New("choose a PNG or JPEG under 40 MB")
	}
	config, format, err := image.DecodeConfig(bytes.NewReader(data))
	if err != nil || (format != "png" && format != "jpeg") {
		return raster{}, errors.New("choose a readable PNG or JPEG")
	}
	if config.Width < 1 || config.Height < 1 || config.Width > pixelLimit/config.Height || config.Width > 12000 || config.Height > 12000 {
		return raster{}, errors.New("choose an image below 24 megapixels and 12000 px on each side")
	}
	src, _, err := image.Decode(bytes.NewReader(data))
	if err != nil {
		return raster{}, fmt.Errorf("could not decode %s: %w", format, err)
	}
	flat := image.NewRGBA(image.Rect(0, 0, config.Width, config.Height))
	draw.Draw(flat, flat.Bounds(), image.NewUniform(color.RGBA{15, 20, 29, 255}), image.Point{}, draw.Src)
	draw.Draw(flat, flat.Bounds(), src, src.Bounds().Min, draw.Over)
	for i := 0; i < len(flat.Pix); i += 4 {
		flat.Pix[i], flat.Pix[i+2], flat.Pix[i+3] = flat.Pix[i+2], flat.Pix[i], 0
	}
	return raster{config.Width, config.Height, flat.Pix}, nil
}

func (e evidence) image() (raster, error) {
	file, err := bundled.Open("evidence/" + e.File)
	if err != nil {
		return raster{}, err
	}
	defer file.Close()
	return readRaster(file)
}

func openRaster(path string) (raster, error) {
	file, err := os.Open(path)
	if err != nil {
		return raster{}, err
	}
	defer file.Close()
	if info, err := file.Stat(); err != nil || !info.Mode().IsRegular() {
		return raster{}, errors.New("choose a screenshot file")
	}
	return readRaster(file)
}

type box struct{ x, y, w, h int }

func (b box) inset(nx, ny int) box { return box{b.x + nx, b.y + ny, b.w - 2*nx, b.h - 2*ny} }

func fit(srcW, srcH int, area box, zoom int) box {
	if srcW < 1 || srcH < 1 || area.w < 1 || area.h < 1 || zoom < 1 {
		return box{}
	}
	w, h := area.w, area.h
	if int64(w)*int64(srcH) <= int64(h)*int64(srcW) {
		h = max(1, w*srcH/srcW)
	} else {
		w = max(1, h*srcW/srcH)
	}
	w, h = max(1, w*zoom/100), max(1, h*zoom/100)
	return box{area.x + (area.w-w)/2, area.y + (area.h-h)/2, w, h}
}

func guideBounds(screen box) box {
	left, top, bottom := screen.w*4/100, screen.h*7/100, screen.h*5/100
	return box{screen.x + left, screen.y + top, screen.w - 2*left, screen.h - top - bottom}
}

func selfTest(profiles []profile, captures []evidence) (string, error) {
	fail := func(name string) (string, error) { return "", fmt.Errorf("self-test: %s", name) }
	if len(profiles) != 3 || profiles[0].Width != 1080 || profiles[0].Height != 2340 ||
		profiles[1].Width != 1206 || profiles[1].Height != 2622 ||
		profiles[2].Width != 1320 || profiles[2].Height != 2868 {
		return fail("display resolutions")
	}
	if fit(3, 6, box{10, 20, 200, 300}, 100) != (box{35, 20, 150, 300}) ||
		fit(6, 3, box{10, 20, 200, 300}, 100) != (box{10, 120, 200, 100}) ||
		fit(6, 3, box{10, 20, 200, 300}, 125) != (box{-15, 107, 250, 125}) ||
		fit(6, 3, box{0, 0, 0, 50}, 100) != (box{}) {
		return fail("aspect-fit and centered zoom")
	}
	if guideBounds(box{2, 5, 100, 200}) != (box{6, 19, 92, 176}) {
		return fail("guide geometry")
	}
	im := image.NewNRGBA(image.Rect(0, 0, 2, 2))
	im.SetNRGBA(0, 0, color.NRGBA{1, 2, 3, 255})
	im.SetNRGBA(0, 1, color.NRGBA{10, 20, 30, 255})
	var data bytes.Buffer
	if err := png.Encode(&data, im); err != nil {
		return "", err
	}
	img, err := readRaster(&data)
	if err != nil || img.width != 2 || img.height != 2 ||
		!bytes.Equal(img.pixels[:4], []byte{3, 2, 1, 0}) ||
		!bytes.Equal(img.pixels[4:8], []byte{29, 20, 15, 0}) ||
		!bytes.Equal(img.pixels[8:12], []byte{30, 20, 10, 0}) {
		return fail("top-down PNG, alpha compositing, and Win32 BGR pixel order")
	}
	data.Reset()
	if err := jpeg.Encode(&data, im, nil); err != nil {
		return "", err
	}
	if img, err = readRaster(&data); err != nil || img.width != 2 || img.height != 2 {
		return fail("JPEG decode")
	}
	if _, err = readRaster(strings.NewReader("not an image")); err == nil {
		return fail("invalid file rejected")
	}
	for _, e := range captures {
		img, err := e.image()
		if err != nil {
			return fail(e.File + ": " + err.Error())
		}
		if (e.Width > 0 && img.width != e.Width) || (e.Height > 0 && img.height != e.Height) {
			return fail(e.File + ": dimensions differ from capture provenance")
		}
		if e.SHA256 != "" {
			source, err := bundled.ReadFile("evidence/" + e.File)
			if err != nil || fmt.Sprintf("%x", sha256.Sum256(source)) != e.SHA256 {
				return fail(e.File + ": checksum differs from capture provenance")
			}
		}
	}
	return fmt.Sprintf("PASS: %d frame profiles, %d evidence images, aspect/zoom/guides, PNG/JPEG import, and BGRX pixel order. This is not an iOS runtime test.\n", len(profiles), len(captures)), nil
}

func main() {
	options := os.Args[1:]
	profiles, captures, err := readAssets()
	if len(options) > 0 && (options[0] == "--self-test" || strings.HasPrefix(options[0], "--self-test=")) {
		report := ""
		if err == nil {
			report, err = selfTest(profiles, captures)
		}
		if err != nil {
			report = "FAIL: " + err.Error() + "\n"
		}
		if path := strings.TrimPrefix(options[0], "--self-test="); path != options[0] && path != "" {
			if writeErr := os.WriteFile(path, []byte(report), 0644); writeErr != nil {
				fmt.Fprintln(os.Stderr, writeErr)
				os.Exit(1)
			}
		} else {
			fmt.Print(report)
		}
		if err != nil {
			os.Exit(1)
		}
		return
	}
	if err != nil {
		showFatal(err)
		os.Exit(1)
	}
	var opening string
	if len(options) == 1 {
		opening = options[0]
	} else if len(options) == 2 && options[0] == "--open" {
		opening = options[1]
	} else if len(options) > 0 {
		showFatal(errors.New("pass one PNG or JPEG, or use --self-test=report.txt"))
		os.Exit(2)
	}
	if err = runWindow(profiles, captures, opening); err != nil {
		showFatal(err)
		os.Exit(1)
	}
}
