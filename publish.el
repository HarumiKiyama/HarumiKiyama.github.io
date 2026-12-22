;;; publish.el --- Build the Pages site from Org -*- lexical-binding: t; -*-

(require 'ox-html)
(require 'xml)
(require 'cl-lib)

(defconst harumi/blog-root (file-name-directory (or load-file-name buffer-file-name)))
(defconst harumi/blog-site (expand-file-name "public/" harumi/blog-root))

(cl-defstruct harumi/post pos slug title date archived)

(defun harumi/blog-posts ()
  "Collect top-level DONE entries including previously published posts."
  (let ((case-fold-search nil) posts seen)
    (org-with-wide-buffer
     (goto-char (point-min))
     (while (re-search-forward "^\\* DONE " nil t)
       (beginning-of-line)
       (let ((slug (org-entry-get nil "EXPORT_FILE_NAME"))
             (date (org-entry-get nil "EXPORT_DATE")))
         (unless (and slug (string-match-p "\\`[a-zA-Z0-9_-]+\\'" slug)
                      (not (member (downcase slug) seen)))
           (user-error "Missing, invalid or duplicate EXPORT_FILE_NAME at %s" (org-get-heading)))
         (push (downcase slug) seen)
         (when (or (not date) (equal date "{{{time(%Y-%m-%d)}}}"))
           (setq date (or (getenv "BLOG_DATE") (format-time-string "%F"))))
         (unless (and (string-match-p "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\'" date)
                      (equal date (format-time-string "%F" (date-to-time (concat date " 00:00:00")))))
           (user-error "Invalid EXPORT_DATE for %s" slug))
         (push (make-harumi/post :pos (point-marker) :slug slug :date date
                                 :title (org-get-heading t t t t)
                                 :archived (member "ARCHIVE" (org-get-tags nil t))) posts))
       (forward-line)))
    (cl-stable-sort (nreverse posts) (lambda (a b) (string> a b)) :key #'harumi/post-date)))

(defun harumi/blog-prepare-tree (tree _backend _info)
  "Use saved results for results-only blocks and publish linked article images."
  (org-element-map tree 'src-block
    (lambda (block)
      (when (string-match-p ":exports[ \t]+results\\>"
                            (or (org-element-property :parameters block) ""))
        (org-element-extract-element block))))
  (org-element-map tree 'link
    (lambda (link)
      (let ((path (org-element-property :path link)))
        (when (and (equal (org-element-property :type link) "file")
                   (string-prefix-p "images/" path))
          (let ((src (expand-file-name path harumi/blog-root))
                (dst (expand-file-name path harumi/blog-site)))
            (unless (and (file-in-directory-p src (expand-file-name "images" harumi/blog-root))
                         (file-in-directory-p dst harumi/blog-site))
              (user-error "Invalid asset path: %s" path))
            (make-directory (file-name-directory dst) t)
            (copy-file src dst t)
            (org-element-put-property link :path (concat "../" path)))))))
  tree)

(defun harumi/blog-html (&optional post)
  "Export one subtree without executing source blocks or exposing drawers."
  (when post (goto-char (harumi/post-pos post)))
  (let ((org-export-use-babel nil)
        (org-export-filter-parse-tree-functions '(harumi/blog-prepare-tree))
        (org-html-htmlize-output-type (and (require 'htmlize nil t) 'css))
        (org-html-validation-link nil)
        (org-html-head "<link rel=\"stylesheet\" href=\"/css/styles.css\"/>
<link rel=\"stylesheet\" href=\"/css/htmlize.css\"/>
<script src=\"/scripts/script.js\"></script><script src=\"/scripts/toc.js\"></script>")
        (org-html-preamble "<nav class=\"nav\"><a href=\"/index.html\" class=\"button\">Home</a>
<a href=\"/rss.xml\" class=\"button\">RSS</a> <a href=\"/about_me.html\" class=\"button\">About</a></nav><hr>")
        (org-html-postamble "<hr class=\"Solid\"><div class=\"info\">Author: %a
<span class=\"brand\"><img src=\"/static/emacs.png\" alt=\"Emacs\"/>
<img src=\"/static/orgmode.png\" width=\"51\" alt=\"Org\"/></span></div>"))
    (let ((html (org-export-as 'html (and post t) nil nil
                              '(:with-tags nil :with-todo-keywords nil :with-drawers nil
                                :with-planning nil :with-clocks nil :section-numbers nil
                                :time-stamp-file nil :with-email nil))))
      (if (not post) html
        (replace-regexp-in-string "</h1>"
          (concat "</h1>\n<div class=\"post-status\">" (harumi/post-date post) "</div>") html t t)))))

(defun harumi/blog-listings (posts site)
  "Build the homepage and RSS feed from the same ordered post list."
  (let ((index (expand-file-name "index.html" site))
        (system-time-locale "C") rows items)
    (dolist (post posts)
      (let* ((title (xml-escape-string (harumi/post-title post)))
             (date (harumi/post-date post))
             (path (concat "articles/" (harumi/post-slug post) ".html"))
             (url (concat "https://harumikiyama.github.io/" path)))
        (push (format "<li><span class=\"timestamp\">[%s]</span>   <a href=\"%s\">%s</a></li>\n"
                      date path title) rows)
        (push (format "<item><title>%s</title><link>%s</link><guid>%s</guid><pubDate>%s</pubDate></item>\n"
                      title url url (format-time-string "%a, %d %b %Y 00:00:00 +0800"
                                                       (date-to-time (concat date " 00:00:00")))) items)))
    (with-temp-buffer
      (insert "#+title: Harumi's Chapel\n#+author: Harumi Kiyama\n#+begin_export html\n<ul class=\"org-ul\">\n"
              (apply #'concat (nreverse rows)) "</ul>\n#+end_export\n")
      (org-mode)
      (let ((html (harumi/blog-html)))
        (with-temp-file index (insert html))))
    (with-temp-file (expand-file-name "rss.xml" site)
      (insert "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<rss version=\"2.0\"><channel>
<title>Harumi's Chapel</title><link>https://harumikiyama.github.io/</link>
<description>Harumi's Chapel</description>\n"
              (apply #'concat (nreverse items)) "</channel></rss>\n"))))

(defun harumi/blog-site-assets (site)
  "Extract shared site assets without switching away from source."
  (let ((default-directory harumi/blog-root)
        (archive (make-temp-file "blog-assets-" nil ".tar")))
    (unwind-protect
        (progn
          (unless (zerop (process-file "git" nil nil nil "archive" "--format=tar"
                                       "-o" archive "origin/master" "--" "css" "scripts" "static"))
            (user-error "Cannot read site assets. Run git fetch origin master"))
          (unless (zerop (process-file "tar" nil nil nil "-xf" archive "-C" site))
            (error "Could not extract site assets")))
      (delete-file archive))))

(defun harumi/blog-export ()
  "Build every DONE post, including archived posts.  Leave the source untouched."
  (interactive)
  (let ((coding-system-for-write 'utf-8-unix)
        (site harumi/blog-site))
    (with-current-buffer (find-file-noselect (expand-file-name "blog.org" harumi/blog-root))
      (org-with-wide-buffer
       (let ((posts (harumi/blog-posts)))
         (when (file-symlink-p (directory-file-name site))
           (user-error "Refusing to replace a symlinked public directory"))
         (when (file-directory-p site) (delete-directory site t))
         (make-directory (expand-file-name "articles" site) t)
         (harumi/blog-site-assets site)
         (dolist (post posts)
           (let ((html (harumi/blog-html post)))
             (with-temp-file (expand-file-name (concat "articles/" (harumi/post-slug post) ".html") site)
               (insert html))))
         (harumi/blog-listings posts site)
         (with-current-buffer (find-file-noselect (expand-file-name "about_me.org" harumi/blog-root))
           (let ((html (harumi/blog-html)))
             (with-temp-file (expand-file-name "about_me.html" site) (insert html))))
         (message "Built %d articles" (length posts)))))))

(defun harumi/blog-archive ()
  "Record dates and archive the exact revision that Pages successfully deployed."
  (with-current-buffer (find-file-noselect (expand-file-name "blog.org" harumi/blog-root))
    (org-with-wide-buffer
     (dolist (post (harumi/blog-posts))
       (goto-char (harumi/post-pos post))
       (unless (equal (org-entry-get nil "EXPORT_DATE") (harumi/post-date post))
         (org-entry-put nil "EXPORT_DATE" (harumi/post-date post)))
       (unless (harumi/post-archived post)
         (org-toggle-tag "ARCHIVE" 'on)))
     (when (buffer-modified-p) (save-buffer)))))
