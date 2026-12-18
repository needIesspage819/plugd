//go:build windows

package main

import (
	"fmt"
	"path/filepath"
	"runtime"
	"syscall"
	"unicode/utf16"
	"unsafe"
)

var (
	k32  = syscall.NewLazyDLL("kernel32.dll") // Windows KnownDLL; also loaded by the Go runtime.
	user = systemDLL("user32.dll")
	gdi  = systemDLL("gdi32.dll")
	com  = systemDLL("comdlg32.dll")

	registerClass = user.NewProc("RegisterClassExW")
	createWindow  = user.NewProc("CreateWindowExW")
	defaultWindow = user.NewProc("DefWindowProcW")
	loadCursor    = user.NewProc("LoadCursorW")
	getDPI        = user.NewProc("GetDpiForWindow")
	getSystemDPI  = user.NewProc("GetDpiForSystem")
	systemInfo    = user.NewProc("SystemParametersInfoW")
	dpiAware      = user.NewProc("SetProcessDPIAware")
	getClient     = user.NewProc("GetClientRect")
	moveWindow    = user.NewProc("MoveWindow")
	showWindow    = user.NewProc("ShowWindow")
	updateWindow  = user.NewProc("UpdateWindow")
	enableWindow  = user.NewProc("EnableWindow")
	focusWindow   = user.NewProc("SetFocus")
	getMessage    = user.NewProc("GetMessageW")
	dialogMessage = user.NewProc("IsDialogMessageW")
	keyState      = user.NewProc("GetKeyState")
	translate     = user.NewProc("TranslateMessage")
	dispatch      = user.NewProc("DispatchMessageW")
	postQuit      = user.NewProc("PostQuitMessage")
	send          = user.NewProc("SendMessageW")
	invalidate    = user.NewProc("InvalidateRect")
	beginPaint    = user.NewProc("BeginPaint")
	endPaint      = user.NewProc("EndPaint")
	fillRect      = user.NewProc("FillRect")
	drawText      = user.NewProc("DrawTextW")
	messageBox    = user.NewProc("MessageBoxW")
	openClipboard = user.NewProc("OpenClipboard")
	emptyClip     = user.NewProc("EmptyClipboard")
	setClip       = user.NewProc("SetClipboardData")
	closeClip     = user.NewProc("CloseClipboard")

	compatibleDC     = gdi.NewProc("CreateCompatibleDC")
	compatibleBitmap = gdi.NewProc("CreateCompatibleBitmap")
	deleteDC         = gdi.NewProc("DeleteDC")
	bitBlt           = gdi.NewProc("BitBlt")
	createBrush      = gdi.NewProc("CreateSolidBrush")
	createFont       = gdi.NewProc("CreateFontW")
	createPen        = gdi.NewProc("CreatePen")
	deleteObject     = gdi.NewProc("DeleteObject")
	selectObject     = gdi.NewProc("SelectObject")
	textColor        = gdi.NewProc("SetTextColor")
	bkMode           = gdi.NewProc("SetBkMode")
	roundRect        = gdi.NewProc("RoundRect")
	roundRegion      = gdi.NewProc("CreateRoundRectRgn")
	clipRegion       = gdi.NewProc("SelectClipRgn")
	saveDC           = gdi.NewProc("SaveDC")
	restoreDC        = gdi.NewProc("RestoreDC")
	stretchMode      = gdi.NewProc("SetStretchBltMode")
	stretchDIB       = gdi.NewProc("StretchDIBits")
	moveTo           = gdi.NewProc("MoveToEx")
	lineTo           = gdi.NewProc("LineTo")

	moduleHandle = k32.NewProc("GetModuleHandleW")
	globalAlloc  = k32.NewProc("GlobalAlloc")
	globalLock   = k32.NewProc("GlobalLock")
	globalUnlock = k32.NewProc("GlobalUnlock")
	globalFree   = k32.NewProc("GlobalFree")
	openDialog   = com.NewProc("GetOpenFileNameW")
	dialogError  = com.NewProc("CommDlgExtendedError")
)

const (
	idFrame = 101 + iota
	idCapture
	idZoom
	idGuides
	idOpen
	idSource
)

const (
	wmDestroy       = 0x0002
	wmSize          = 0x0005
	wmPaint         = 0x000F
	wmEraseBkgnd    = 0x0014
	wmGetMinMaxInfo = 0x0024
	wmSetFont       = 0x0030
	wmKeyDown       = 0x0100
	wmCommand       = 0x0111
	wmColorStatic   = 0x0138

	wsVisible  = 0x10000000
	wsChild    = 0x40000000
	wsTabstop  = 0x00010000
	wsVScroll  = 0x00200000
	wsFrame    = 0x00CF0000
	wsClipKids = 0x02000000

	cbAddString = 0x0143
	cbGetCurSel = 0x0147
	cbSetCurSel = 0x014E
	cbDelete    = 0x0144
	bmGetCheck  = 0x00F0
	bmSetCheck  = 0x00F1
)

type point struct{ x, y int32 }
type rect struct{ left, top, right, bottom int32 }

type message struct {
	window  uintptr
	msg     uint32
	wparam  uintptr
	lparam  uintptr
	time    uint32
	pt      point
	private uint32
}

type paintInfo struct {
	dc      uintptr
	erase   int32
	paint   rect
	restore int32
	update  int32
	pad     [32]byte
}

type windowClass struct {
	size     uint32
	style    uint32
	callback uintptr
	clsExtra int32
	wndExtra int32
	instance uintptr
	icon     uintptr
	cursor   uintptr
	bg       uintptr
	menu     *uint16
	name     *uint16
	small    uintptr
}

type openFileName struct {
	size       uint32
	owner      uintptr
	instance   uintptr
	filter     *uint16
	custom     *uint16
	customLen  uint32
	filterIdx  uint32
	file       *uint16
	fileLen    uint32
	titleFile  *uint16
	titleLen   uint32
	dir        *uint16
	title      *uint16
	flags      uint32
	fileOffset uint16
	extOffset  uint16
	defExt     *uint16
	data       uintptr
	hook       uintptr
	template   *uint16
	reserved   uintptr
	reserved32 uint32
	flagsEx    uint32
}

type bitmapHeader struct {
	size     uint32
	width    int32
	height   int32
	planes   uint16
	bits     uint16
	compress uint32
	sizeImg  uint32
	xPels    int32
	yPels    int32
	clrUsed  uint32
	clrImp   uint32
}

type minMaxInfo struct{ reserved, size, position, min, max point }

type window struct {
	hwnd, railBrush, controlFont uintptr
	profiles                     []profile
	captures                     []evidence
	controls                     map[int]uintptr
	labels                       [3]uintptr
	dpi, workWidth, workHeight   int
	frame, capture, zoom         int
	guides, imported             bool
	picture, importedPicture     raster
	fileName                     string
	notice                       string
}

// Do not let an unsigned DLL next to a downloaded preview replace a system import.
func systemDLL(name string) *syscall.LazyDLL {
	var buffer [32768]uint16
	n, _, err := k32.NewProc("GetSystemDirectoryW").Call(uintptr(unsafe.Pointer(&buffer[0])), uintptr(len(buffer)))
	if n == 0 || n >= uintptr(len(buffer)) {
		panic(fmt.Errorf("locate the Windows system directory: %w", err))
	}
	return syscall.NewLazyDLL(filepath.Join(syscall.UTF16ToString(buffer[:n]), name))
}

func wide(s string) *uint16 {
	p, err := syscall.UTF16PtrFromString(s)
	if err != nil {
		return nil
	}
	return p
}

func rgb(r, g, b uint32) uintptr {
	return uintptr(r | g<<8 | b<<16)
}

var (
	rail    = rgb(21, 27, 38)
	surface = rgb(12, 17, 25)
	ink     = rgb(239, 243, 249)
	sub     = rgb(172, 188, 210)
	accent  = rgb(157, 240, 177)
	stroke  = rgb(54, 67, 87)
)

func toRect(b box) rect {
	return rect{int32(b.x), int32(b.y), int32(b.x + b.w), int32(b.y + b.h)}
}

func showFatal(err error) {
	messageBox.Call(0, uintptr(unsafe.Pointer(wide(err.Error()))), uintptr(unsafe.Pointer(wide("Plugd Preview"))), 0x10)
}

func runWindow(profiles []profile, captures []evidence, initialPath string) error {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	if dpiAware.Find() == nil {
		dpiAware.Call()
	}
	w := &window{profiles: profiles, captures: captures, guides: true, capture: -1, dpi: 96,
		workWidth: 1080, workHeight: 770, controls: make(map[int]uintptr)}
	if getSystemDPI.Find() == nil {
		if d, _, _ := getSystemDPI.Call(); d >= 96 && d <= 480 {
			w.dpi = int(d)
		}
	}
	var work rect
	if ok, _, _ := systemInfo.Call(0x0030, 0, uintptr(unsafe.Pointer(&work)), 0); ok != 0 {
		w.workWidth, w.workHeight = int(work.right-work.left), int(work.bottom-work.top)
	}
	hInstance, _, _ := moduleHandle.Call(0)
	cursor, _, _ := loadCursor.Call(0, 32512) // IDC_ARROW
	className := wide("PlugdPreviewVisualQA")
	wc := windowClass{size: uint32(unsafe.Sizeof(windowClass{})), callback: syscall.NewCallback(w.windowProc),
		instance: hInstance, cursor: cursor, name: className}
	if ok, _, err := registerClass.Call(uintptr(unsafe.Pointer(&wc))); ok == 0 {
		return fmt.Errorf("register preview window: %w", err)
	}
	const useDefault = 0x80000000
	h, _, err := createWindow.Call(0, uintptr(unsafe.Pointer(className)), uintptr(unsafe.Pointer(wide("Plugd Windows Preview"))), wsFrame|wsClipKids,
		useDefault, useDefault, uintptr(min(w.scale(1080), w.workWidth)), uintptr(min(w.scale(770), w.workHeight)), 0, 0, hInstance, 0)
	if h == 0 {
		return fmt.Errorf("open preview window: %w", err)
	}
	w.hwnd = h
	if getDPI.Find() == nil {
		if d, _, _ := getDPI.Call(h); d >= 96 && d <= 480 {
			w.dpi = int(d)
		}
	}
	w.railBrush, _, _ = createBrush.Call(rail)
	defer deleteObject.Call(w.railBrush)
	w.controlFont = w.font(13, 400)
	defer deleteObject.Call(w.controlFont)
	if err = w.setupControls(hInstance); err != nil {
		return err
	}
	if len(w.captures) > 0 {
		w.selectCapture(0)
	} else {
		w.notice = "Open a PNG or JPEG to begin."
	}
	if initialPath != "" {
		w.importFile(initialPath)
	}
	w.layoutControls()
	showWindow.Call(h, 5)
	updateWindow.Call(h)
	focusWindow.Call(w.controls[idFrame])
	var m message
	for {
		result, _, err := getMessage.Call(uintptr(unsafe.Pointer(&m)), 0, 0, 0)
		if int32(result) < 0 {
			return fmt.Errorf("preview event loop: %w", err)
		}
		if result == 0 {
			return nil
		}
		if m.msg == wmKeyDown && (m.wparam == 'O' || m.wparam == 'G') {
			ctrl, _, _ := keyState.Call(0x11)
			if int16(ctrl) < 0 {
				if m.wparam == 'O' {
					w.chooseFile()
				} else {
					w.guides = !w.guides
					send.Call(w.controls[idGuides], bmSetCheck, boolValue(w.guides), 0)
					w.redraw()
				}
				continue
			}
		}
		if handled, _, _ := dialogMessage.Call(h, uintptr(unsafe.Pointer(&m))); handled != 0 {
			continue
		}
		translate.Call(uintptr(unsafe.Pointer(&m)))
		dispatch.Call(uintptr(unsafe.Pointer(&m)))
	}
}

func (w *window) scale(n int) int { return (n*w.dpi + 48) / 96 }

func (w *window) font(size, weight int) uintptr {
	f, _, _ := createFont.Call(uintptr(-w.scale(size)), 0, 0, 0, uintptr(weight), 0, 0, 0, 1, 0, 0, 5, 0, uintptr(unsafe.Pointer(wide("Segoe UI"))))
	return f
}

func (w *window) setupControls(instance uintptr) error {
	newControl := func(class, label string, id int, style uintptr) (uintptr, error) {
		h, _, err := createWindow.Call(0, uintptr(unsafe.Pointer(wide(class))), uintptr(unsafe.Pointer(wide(label))), wsVisible|wsChild|style,
			0, 0, 20, 25, w.hwnd, uintptr(id), instance, 0)
		if h == 0 {
			return 0, fmt.Errorf("create %s control: %w", label, err)
		}
		send.Call(h, wmSetFont, w.controlFont, 0)
		return h, nil
	}
	for i, name := range []string{"Device frame", "Reference capture", "Preview zoom"} {
		h, err := newControl("STATIC", name, 0, 0)
		if err != nil {
			return err
		}
		w.labels[i] = h
		h, err = newControl("COMBOBOX", name, idFrame+i, wsTabstop|wsVScroll|3)
		if err != nil {
			return err
		}
		w.controls[idFrame+i] = h
	}
	for _, setting := range []struct {
		id    int
		label string
		style uintptr
	}{
		{idGuides, "Safe-area &guides", 3},
		{idOpen, "&Open PNG/JPEG…", 0},
		{idSource, "Copy &source link", 0},
	} {
		h, err := newControl("BUTTON", setting.label, setting.id, wsTabstop|setting.style)
		if err != nil {
			return err
		}
		w.controls[setting.id] = h
	}
	for _, p := range w.profiles {
		send.Call(w.controls[idFrame], cbAddString, 0, uintptr(unsafe.Pointer(wide(p.Name))))
	}
	for _, c := range w.captures {
		send.Call(w.controls[idCapture], cbAddString, 0, uintptr(unsafe.Pointer(wide(c.title()))))
	}
	for _, label := range []string{"Fit", "110%", "125%"} {
		send.Call(w.controls[idZoom], cbAddString, 0, uintptr(unsafe.Pointer(wide(label))))
	}
	send.Call(w.controls[idFrame], cbSetCurSel, 0, 0)
	send.Call(w.controls[idZoom], cbSetCurSel, 0, 0)
	send.Call(w.controls[idGuides], bmSetCheck, 1, 0)
	enableWindow.Call(w.controls[idSource], 0)
	return nil
}

func (w *window) layoutControls() {
	place := func(h uintptr, x, y, width, height int) {
		moveWindow.Call(h, uintptr(w.scale(x)), uintptr(w.scale(y)), uintptr(w.scale(width)), uintptr(w.scale(height)), 1)
	}
	var client rect
	getClient.Call(w.hwnd, uintptr(unsafe.Pointer(&client)))
	rows, labelGap, guides, open, source := []int{127, 208, 289}, 23, 373, 427, 477
	if int(client.bottom) < w.scale(570) {
		rows, labelGap, guides, open, source = []int{67, 116, 165}, 17, 213, 247, 289
	}
	for i, y := range rows {
		place(w.labels[i], 25, y, 228, labelGap)
		place(w.controls[idFrame+i], 25, y+labelGap, 228, 330)
	}
	place(w.controls[idGuides], 25, guides, 228, 28)
	place(w.controls[idOpen], 25, open, 228, 36)
	place(w.controls[idSource], 25, source, 228, 31)
}

func boolValue(value bool) uintptr {
	if value {
		return 1
	}
	return 0
}

func (w *window) redraw() {
	if w.hwnd != 0 {
		invalidate.Call(w.hwnd, 0, 0)
	}
}

func (w *window) windowProc(h, event, wp, lp uintptr) uintptr {
	switch event {
	case wmGetMinMaxInfo:
		m := (*minMaxInfo)(unsafe.Pointer(lp))
		m.min = point{int32(min(w.scale(690), w.workWidth)), int32(min(w.scale(560), w.workHeight))}
		return 0
	case wmEraseBkgnd:
		return 1
	case wmSize:
		if len(w.controls) > 0 {
			w.layoutControls()
		}
		w.redraw()
	case wmColorStatic:
		if w.railBrush == 0 {
			break
		}
		textColor.Call(wp, sub)
		bkMode.Call(wp, 1)
		return w.railBrush
	case wmPaint:
		w.paint(h)
		return 0
	case wmCommand:
		id, notification := int(wp&0xffff), wp>>16&0xffff
		if notification == 1 && id >= idFrame && id <= idZoom {
			value, _, _ := send.Call(w.controls[id], cbGetCurSel, 0, 0)
			i := int32(value)
			if i >= 0 {
				switch id {
				case idFrame:
					w.frame = int(i)
					w.notice = ""
				case idCapture:
					if int(i) < len(w.captures) {
						w.selectCapture(int(i))
					} else if len(w.importedPicture.pixels) > 0 {
						w.picture, w.imported, w.notice = w.importedPicture, true, ""
						enableWindow.Call(w.controls[idSource], 0)
					}
				case idZoom:
					w.zoom = int(i)
				}
			}
			w.redraw()
			return 0
		}
		if notification != 0 {
			break
		}
		switch id {
		case idGuides:
			state, _, _ := send.Call(w.controls[idGuides], bmGetCheck, 0, 0)
			w.guides = state == 1
			w.redraw()
		case idOpen:
			w.chooseFile()
		case idSource:
			if !w.imported && w.capture >= 0 && w.captures[w.capture].Run != "" {
				if copyText(w.hwnd, w.captures[w.capture].Run) {
					w.notice = "Source link copied."
				} else {
					w.notice = "Clipboard unavailable. Try again."
				}
				w.redraw()
			}
		default:
			break
		}
		return 0
	case wmDestroy:
		postQuit.Call(0)
		return 0
	}
	v, _, _ := defaultWindow.Call(h, event, wp, lp)
	return v
}

func (w *window) selectCapture(index int) {
	img, err := w.captures[index].image()
	if err != nil {
		w.notice = "Could not open the reference capture."
		messageBox.Call(w.hwnd, uintptr(unsafe.Pointer(wide(err.Error()))), uintptr(unsafe.Pointer(wide("Capture unavailable"))), 0x30)
		return
	}
	w.picture, w.capture, w.imported, w.notice = img, index, false, ""
	send.Call(w.controls[idCapture], cbSetCurSel, uintptr(index), 0)
	enableWindow.Call(w.controls[idSource], boolValue(w.captures[index].Run != ""))
}

func (w *window) importFile(path string) {
	img, err := openRaster(path)
	if err != nil {
		messageBox.Call(w.hwnd, uintptr(unsafe.Pointer(wide(err.Error()))), uintptr(unsafe.Pointer(wide("Could not open screenshot"))), 0x30)
		return
	}
	w.picture, w.importedPicture, w.imported, w.fileName = img, img, true, filepath.Base(path)
	w.notice = "Imported locally. Nothing was uploaded."
	send.Call(w.controls[idCapture], cbDelete, uintptr(len(w.captures)), 0)
	send.Call(w.controls[idCapture], cbAddString, 0, uintptr(unsafe.Pointer(wide("Imported image"))))
	send.Call(w.controls[idCapture], cbSetCurSel, uintptr(len(w.captures)), 0)
	enableWindow.Call(w.controls[idSource], 0)
	w.redraw()
}

func (w *window) chooseFile() {
	buffer := make([]uint16, 32768)
	filter := utf16.Encode([]rune("Screenshots (*.png;*.jpg;*.jpeg)\x00*.png;*.jpg;*.jpeg\x00\x00"))
	conf := openFileName{size: uint32(unsafe.Sizeof(openFileName{})), owner: w.hwnd, filter: &filter[0], filterIdx: 1,
		file: &buffer[0], fileLen: uint32(len(buffer)), title: wide("Open a Plugd screenshot"),
		flags: 0x00080000 | 0x00001000 | 0x00000800 | 0x00000008} // Explorer, existing file and directory, no CWD change
	if ok, _, _ := openDialog.Call(uintptr(unsafe.Pointer(&conf))); ok != 0 {
		w.importFile(syscall.UTF16ToString(buffer))
	} else if code, _, _ := dialogError.Call(); code != 0 {
		w.notice = fmt.Sprintf("Could not open the file picker (0x%X).", code)
		w.redraw()
	}
}

func copyText(owner uintptr, value string) bool {
	data, err := syscall.UTF16FromString(value)
	if err != nil {
		return false
	}
	if opened, _, _ := openClipboard.Call(owner); opened == 0 {
		return false
	}
	defer closeClip.Call()
	if cleared, _, _ := emptyClip.Call(); cleared == 0 {
		return false
	}
	block, _, _ := globalAlloc.Call(2, uintptr(len(data)*2)) // GMEM_MOVEABLE
	if block == 0 {
		return false
	}
	dst, _, _ := globalLock.Call(block)
	if dst == 0 {
		globalFree.Call(block)
		return false
	}
	copy(unsafe.Slice((*uint16)(unsafe.Pointer(dst)), len(data)), data)
	globalUnlock.Call(block)
	if ok, _, _ := setClip.Call(13, block); ok == 0 { // CF_UNICODETEXT
		globalFree.Call(block)
		return false
	}
	return true // Windows now owns the allocation.
}

func fill(dc uintptr, b box, color uintptr) {
	if b.w < 1 || b.h < 1 {
		return
	}
	r := toRect(b)
	brush, _, _ := createBrush.Call(color)
	if brush != 0 {
		defer deleteObject.Call(brush)
		fillRect.Call(dc, uintptr(unsafe.Pointer(&r)), brush)
	}
}

func rounded(dc uintptr, b box, radius int, color, edge uintptr) {
	if b.w < 1 || b.h < 1 {
		return
	}
	brush, _, _ := createBrush.Call(color)
	pen, _, _ := createPen.Call(0, 1, edge)
	oldBrush, _, _ := selectObject.Call(dc, brush)
	oldPen, _, _ := selectObject.Call(dc, pen)
	roundRect.Call(dc, uintptr(b.x), uintptr(b.y), uintptr(b.x+b.w), uintptr(b.y+b.h), uintptr(radius), uintptr(radius))
	selectObject.Call(dc, oldBrush)
	selectObject.Call(dc, oldPen)
	deleteObject.Call(brush)
	deleteObject.Call(pen)
}

func caption(dc, font uintptr, b box, contents string, color uintptr, flags uintptr) {
	if b.w < 1 || b.h < 1 || contents == "" {
		return
	}
	old, _, _ := selectObject.Call(dc, font)
	defer selectObject.Call(dc, old)
	r := toRect(b)
	bkMode.Call(dc, 1)
	textColor.Call(dc, color)
	drawText.Call(dc, uintptr(unsafe.Pointer(wide(contents))), ^uintptr(0), uintptr(unsafe.Pointer(&r)), flags|0x800) // DT_NOPREFIX
}

func drawImage(dc uintptr, img raster, b box) {
	if len(img.pixels) == 0 || b.w < 1 || b.h < 1 {
		return
	}
	h := bitmapHeader{size: 40, width: int32(img.width), height: -int32(img.height), planes: 1, bits: 32}
	stretchMode.Call(dc, 4) // HALFTONE
	stretchDIB.Call(dc, uintptr(b.x), uintptr(b.y), uintptr(b.w), uintptr(b.h), 0, 0, uintptr(img.width), uintptr(img.height),
		uintptr(unsafe.Pointer(&img.pixels[0])), uintptr(unsafe.Pointer(&h)), 0, 0x00CC0020)
}

func writeGuide(dc uintptr, b box) {
	if b.w < 1 || b.h < 1 {
		return
	}
	p, _, _ := createPen.Call(1, 1, accent) // PS_DASH
	old, _, _ := selectObject.Call(dc, p)
	defer deleteObject.Call(p)
	defer selectObject.Call(dc, old)
	x1, y1, x2, y2 := uintptr(b.x), uintptr(b.y), uintptr(b.x+b.w), uintptr(b.y+b.h)
	moveTo.Call(dc, x1, y1, 0)
	lineTo.Call(dc, x2, y1)
	lineTo.Call(dc, x2, y2)
	lineTo.Call(dc, x1, y2)
	lineTo.Call(dc, x1, y1)
}

func (w *window) paint(h uintptr) {
	var p paintInfo
	dc, _, _ := beginPaint.Call(h, uintptr(unsafe.Pointer(&p)))
	if dc == 0 {
		return
	}
	defer endPaint.Call(h, uintptr(unsafe.Pointer(&p)))
	var whole rect
	getClient.Call(h, uintptr(unsafe.Pointer(&whole)))
	width, height := int(whole.right), int(whole.bottom)
	if width < 1 || height < 1 {
		return
	}
	canvas := dc
	mem, _, _ := compatibleDC.Call(dc)
	if mem != 0 {
		defer deleteDC.Call(mem)
		bm, _, _ := compatibleBitmap.Call(dc, uintptr(width), uintptr(height))
		if bm != 0 {
			defer deleteObject.Call(bm)
			old, _, _ := selectObject.Call(mem, bm)
			defer selectObject.Call(mem, old)
			canvas = mem
		}
	}
	w.scene(canvas, width, height)
	if canvas != dc {
		bitBlt.Call(dc, 0, 0, uintptr(width), uintptr(height), canvas, 0, 0, 0x00CC0020)
	}
}

func (w *window) scene(dc uintptr, width, height int) {
	d := w.scale
	fill(dc, box{0, 0, width, height}, surface)
	fill(dc, box{0, 0, d(280), height}, rail)
	fill(dc, box{d(279), 0, 1, height}, stroke)
	h1, title, regular, small := w.font(31, 700), w.font(17, 600), w.font(14, 400), w.font(12, 400)
	defer deleteObject.Call(h1)
	defer deleteObject.Call(title)
	defer deleteObject.Call(regular)
	defer deleteObject.Call(small)
	headerY, labelY := 23, 68
	if height < d(570) {
		headerY, labelY = 6, 47
	}
	caption(dc, h1, box{d(24), d(headerY), d(240), d(43)}, "Plugd Preview", ink, 0x20)
	caption(dc, small, box{d(27), d(labelY), d(230), d(19)}, "WINDOWS  /  VISUAL QA", accent, 0x20)
	if height > d(570) {
		caption(dc, regular, box{d(26), d(520), d(225), d(42)}, "Screenshots only. No iOS apps, widgets, or live animations run here.", sub, 0x10)
	}
	if height > d(621) {
		caption(dc, small, box{d(26), height - d(43), d(230), d(20)}, "CTRL+O   OPEN    /    CTRL+G   GUIDES", sub, 0x20)
	}
	x := d(303)
	textArea := width - x - d(25)
	model := w.profiles[w.frame]
	caption(dc, title, box{x, d(21), textArea, d(27)}, model.Name, ink, 0x20)
	modelSub := fmt.Sprintf("%d × %d display  /  preview frame only", model.Width, model.Height)
	caption(dc, regular, box{x, d(49), textArea, d(21)}, modelSub, sub, 0x20)
	fill(dc, box{x, d(76), textArea, 1}, stroke)
	if w.guides {
		caption(dc, small, box{x, d(82), textArea, d(21)}, "GUIDES ARE APPROXIMATE, NOT iOS INSETS", accent, 0x20)
	}
	viewport := box{x, d(112), textArea, height - d(212)}
	screen := fit(model.Width, model.Height, viewport.inset(d(12), 0), 100)
	if screen.w > 0 && screen.h > 0 {
		frame := screen.inset(-d(7), -d(7))
		rounded(dc, frame, max(12, frame.w/7), rgb(33, 43, 59), stroke)
		rounded(dc, screen, max(10, screen.w/8), rgb(7, 10, 17), rgb(7, 10, 17))
		if len(w.picture.pixels) > 0 {
			view := fit(w.picture.width, w.picture.height, screen, []int{100, 110, 125}[w.zoom])
			state, _, _ := saveDC.Call(dc)
			region, _, _ := roundRegion.Call(uintptr(screen.x), uintptr(screen.y), uintptr(screen.x+screen.w),
				uintptr(screen.y+screen.h), uintptr(max(10, screen.w/8)), uintptr(max(10, screen.w/8)))
			if state != 0 && region != 0 {
				clipRegion.Call(dc, region)
				drawImage(dc, w.picture, view)
			}
			if state != 0 {
				restoreDC.Call(dc, state)
			}
			if region != 0 {
				deleteObject.Call(region)
			}
		} else {
			caption(dc, small, box{screen.x + d(8), screen.y + screen.h/2, screen.w - d(16), d(36)}, "Open a screenshot", sub, 0x0001|0x0020)
		}
		if w.guides {
			writeGuide(dc, guideBounds(screen))
			// The rail calls this illustrative: don't paint hardware over a reference except in guide mode.
			wid := screen.w * 23 / 100
			if model.Cutout == "notch" {
				wid = screen.w * 51 / 100
			}
			high := max(4, screen.h*28/1000)
			rounded(dc, box{screen.x + (screen.w-wid)/2, screen.y + screen.h/120, wid, high}, high, rgb(7, 10, 17), stroke)
		}
	}
	bottom := height - d(84)
	fill(dc, box{x, bottom, textArea, 1}, stroke)
	name, provenance, note := "No screenshot loaded", "Use Open PNG/JPEG… to select a local capture.", w.notice
	if w.imported {
		name = w.fileName
		provenance = fmt.Sprintf("Local file · %d × %d · source device not inferred", w.picture.width, w.picture.height)
	} else if w.capture >= 0 {
		e := w.captures[w.capture]
		name = e.title()
		commit := e.Commit
		if len(commit) > 10 {
			commit = commit[:10]
		}
		provenance = fmt.Sprintf("%s Simulator · %d × %d · build %s", e.Device, w.picture.width, w.picture.height, commit)
		if e.OS != "" {
			provenance = fmt.Sprintf("%s Simulator · %s · %d × %d · build %s", e.Device, e.OS, w.picture.width, w.picture.height, commit)
		}
		if note == "" {
			note = e.Scope
		}
	}
	caption(dc, title, box{x, bottom + d(7), textArea, d(24)}, name, ink, 0x20|0x8000)
	caption(dc, regular, box{x, bottom + d(34), textArea, d(20)}, provenance, sub, 0x20|0x8000)
	caption(dc, small, box{x, bottom + d(57), textArea, d(20)}, note, accent, 0x20|0x8000)
}
