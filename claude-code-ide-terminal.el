;;; claude-code-ide-terminal.el --- Terminal mode for Claude Code IDE  -*- lexical-binding: t; -*-

;; Copyright (C) 2025

;; Author: Yoav Orot
;; Keywords: ai, claude, code, assistant, terminal

;; This file is not part of GNU Emacs.

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; This file provides a custom major mode for Claude Code IDE terminal buffers.
;; The mode allows for independent customization of the terminal appearance and
;; behavior without affecting the underlying vterm or eat configuration.

;;; Code:

(require 'cl-lib)

;;; Customization

(defgroup claude-code-ide-terminal nil
  "Terminal mode for Claude Code IDE."
  :group 'claude-code-ide
  :prefix "claude-code-ide-terminal-")

(defcustom claude-code-ide-terminal-mode-hook nil
  "Hook run when entering Claude Code Terminal mode."
  :type 'hook
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-cursor-type 'box
  "Cursor type for Claude Code terminal buffers.
Can be any value accepted by `cursor-type'."
  :type '(choice (const :tag "Block" box)
                 (const :tag "Bar" bar)
                 (const :tag "Underline" hbar)
                 (const :tag "Hollow box" hollow)
                 (const :tag "Hidden" nil))
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-cursor-blink t
  "Whether to blink the cursor in Claude Code terminal buffers."
  :type 'boolean
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-line-spacing nil
  "Line spacing for Claude Code terminal buffers.
Can be nil, an integer (pixels), or a float (relative to font height)."
  :type '(choice (const :tag "Default" nil)
                 (integer :tag "Pixels")
                 (float :tag "Relative to font height"))
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-left-margin-width 0
  "Left margin width in columns for Claude Code terminal buffers."
  :type 'integer
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-right-margin-width 0
  "Right margin width in columns for Claude Code terminal buffers."
  :type 'integer
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-fringe-width nil
  "Fringe width for Claude Code terminal buffers.
Can be nil (use default), an integer (pixels), or a cons (left . right)."
  :type '(choice (const :tag "Default" nil)
                 (integer :tag "Both fringes (pixels)")
                 (cons :tag "Left and right"
                       (integer :tag "Left fringe (pixels)")
                       (integer :tag "Right fringe (pixels)")))
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-scroll-margin 0
  "Scroll margin for Claude Code terminal buffers."
  :type 'integer
  :group 'claude-code-ide-terminal)

(defcustom claude-code-ide-terminal-buffer-read-only nil
  "Whether Claude Code terminal buffers should be read-only by default.
This only affects the buffer's read-only status, not the terminal functionality."
  :type 'boolean
  :group 'claude-code-ide-terminal)

;;; Faces

(defface claude-code-ide-terminal-prompt
  '((t :inherit default))
  "Face for Claude Code terminal prompt."
  :group 'claude-code-ide-terminal)

(defface claude-code-ide-terminal-output
  '((t :inherit default))
  "Face for Claude Code terminal output."
  :group 'claude-code-ide-terminal)

(defface claude-code-ide-terminal-command
  '((t :inherit font-lock-function-name-face))
  "Face for Claude Code terminal commands."
  :group 'claude-code-ide-terminal)

;;; Variables

(defvar-local claude-code-ide-terminal--backend nil
  "The underlying terminal backend (vterm or eat).")

(defvar-local claude-code-ide-terminal--original-mode nil
  "The original major mode before claude-code-ide-terminal-mode.")

;;; Mode Definition

(defvar claude-code-ide-terminal-mode-map
  (let ((map (make-sparse-keymap)))
    ;; Common keybindings that work across both backends
    (define-key map (kbd "S-<return>") #'claude-code-ide-insert-newline)
    (define-key map (kbd "C-<escape>") #'claude-code-ide-send-escape)
    ;; Add more custom keybindings here
    map)
  "Keymap for Claude Code Terminal mode.")

;;;###autoload
(define-derived-mode claude-code-ide-terminal-mode fundamental-mode "Claude Terminal"
  "Major mode for Claude Code IDE terminal buffers.

This mode provides a customizable interface for Claude Code terminal
sessions, allowing independent configuration from the underlying
terminal emulator (vterm or eat).

\\{claude-code-ide-terminal-mode-map}"
  ;; Store the backend information
  (setq-local claude-code-ide-terminal--backend claude-code-ide-terminal-backend)

  ;; Apply customizations
  (claude-code-ide-terminal--apply-customizations)

  ;; Set up buffer-local variables
  (setq-local buffer-read-only claude-code-ide-terminal-buffer-read-only)

  ;; Run mode hook
  (run-mode-hooks 'claude-code-ide-terminal-mode-hook))

(defun claude-code-ide-terminal--apply-customizations ()
  "Apply Claude Code terminal customizations to the current buffer."
  ;; Cursor settings
  (setq-local cursor-type claude-code-ide-terminal-cursor-type)
  (if claude-code-ide-terminal-cursor-blink
      (blink-cursor-mode 1)
    (blink-cursor-mode -1))

  ;; Line spacing
  (when claude-code-ide-terminal-line-spacing
    (setq-local line-spacing claude-code-ide-terminal-line-spacing))

  ;; Margins
  (setq-local left-margin-width claude-code-ide-terminal-left-margin-width)
  (setq-local right-margin-width claude-code-ide-terminal-right-margin-width)

  ;; Fringe
  (when claude-code-ide-terminal-fringe-width
    (if (consp claude-code-ide-terminal-fringe-width)
        (set-window-fringes nil
                            (car claude-code-ide-terminal-fringe-width)
                            (cdr claude-code-ide-terminal-fringe-width))
      (set-window-fringes nil
                          claude-code-ide-terminal-fringe-width
                          claude-code-ide-terminal-fringe-width)))

  ;; Scroll margin
  (setq-local scroll-margin claude-code-ide-terminal-scroll-margin)

  ;; Update margins if changed
  (when (or (> left-margin-width 0) (> right-margin-width 0))
    (set-window-buffer (selected-window) (current-buffer))))

;;; Backend Integration Functions

(defun claude-code-ide-terminal--call-backend-function (function-name &rest args)
  "Call FUNCTION-NAME with ARGS on the appropriate backend.
This is a helper function to abstract backend-specific calls."
  (pcase claude-code-ide-terminal--backend
    ('vterm
     (apply function-name args))
    ('eat
     (apply function-name args))
    (_
     (error "Unknown terminal backend: %s" claude-code-ide-terminal--backend))))

;;; Interactive Commands

(defun claude-code-ide-terminal-send-string (string)
  "Send STRING to the terminal in the current buffer."
  (interactive "sSend string: ")
  (pcase claude-code-ide-terminal--backend
    ('vterm
     (require 'vterm nil t)
     (when (fboundp 'vterm-send-string)
       (vterm-send-string string)))
    ('eat
     (require 'eat nil t)
     (when (and (boundp 'eat-terminal) eat-terminal)
       (eat-term-send-string eat-terminal string)))
    (_
     (error "Unknown terminal backend: %s" claude-code-ide-terminal--backend))))

(defun claude-code-ide-terminal-send-key (key &optional shift meta ctrl)
  "Send KEY to the terminal with optional modifiers SHIFT, META, CTRL."
  (interactive "sKey: ")
  (pcase claude-code-ide-terminal--backend
    ('vterm
     (require 'vterm nil t)
     (when (fboundp 'vterm-send-key)
       (vterm-send-key key shift meta ctrl)))
    ('eat
     ;; For eat, we need to construct the escape sequence manually
     ;; This is a simplified implementation
     (let ((sequence key))
       (when ctrl (setq sequence (concat "C-" sequence)))
       (when meta (setq sequence (concat "M-" sequence)))
       (when shift (setq sequence (concat "S-" sequence)))
       (claude-code-ide-terminal-send-string sequence)))
    (_
     (error "Unknown terminal backend: %s" claude-code-ide-terminal--backend))))

(defun claude-code-ide-terminal-clear ()
  "Clear the terminal screen."
  (interactive)
  (claude-code-ide-terminal-send-string "\C-l"))

(defun claude-code-ide-terminal-copy-mode ()
  "Enter copy mode if supported by the backend."
  (interactive)
  (pcase claude-code-ide-terminal--backend
    ('vterm
     (when (fboundp 'vterm-copy-mode)
       (vterm-copy-mode 1)))
    ('eat
     ;; eat has different copy mode functionality
     (when (fboundp 'eat-char-mode)
       (eat-char-mode)))
    (_
     (message "Copy mode not supported for backend: %s" claude-code-ide-terminal--backend))))

;;; Utility Functions

(defun claude-code-ide-terminal-backend-p (backend)
  "Return t if the current buffer uses BACKEND."
  (eq claude-code-ide-terminal--backend backend))

(defun claude-code-ide-terminal-buffer-p (&optional buffer)
  "Return t if BUFFER (or current buffer) is a Claude Code terminal buffer."
  (with-current-buffer (or buffer (current-buffer))
    (eq major-mode 'claude-code-ide-terminal-mode)))

(defun claude-code-ide-terminal-refresh-customizations ()
  "Refresh terminal customizations in the current buffer."
  (interactive)
  (when (claude-code-ide-terminal-buffer-p)
    (claude-code-ide-terminal--apply-customizations)
    (message "Claude Code terminal customizations refreshed")))

;;; Mode Setup Function

(defun claude-code-ide-terminal--setup-mode (buffer backend)
  "Set up claude-code-ide-terminal-mode in BUFFER for BACKEND."
  (when (and (boundp 'claude-code-ide-use-custom-terminal-mode)
             claude-code-ide-use-custom-terminal-mode)
    (with-current-buffer buffer
      (setq-local claude-code-ide-terminal--backend backend)
      ;; Store the current major mode before switching
      (setq-local claude-code-ide-terminal--original-mode major-mode)
      ;; Enable our custom mode
      (claude-code-ide-terminal-mode))))

(provide 'claude-code-ide-terminal)

;;; claude-code-ide-terminal.el ends here
