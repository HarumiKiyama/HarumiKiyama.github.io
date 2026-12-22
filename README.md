# Harumi's Chapel

在 `source` 分支编辑 `blog.org` 和 `about_me.org`。这个仓库公开，草稿也能在 GitHub 阅读。`source` 与 `master` 的提交历史独立，无需合并。

Actions 将同一份构建产物提交到 `master` 并部署到 Pages。网站样式、脚本和公共图标在 `master` 的 `css/`、`scripts/` 和 `static/` 中维护。修改这些资源后，下一次推送 `source` 时生效。其余目录和文件由构建生成，请勿直接编辑。产物相同时跳过提交。

## 写作与发布

每篇文章使用一个一级标题。将状态改为 `DONE` 时，填写唯一的 `EXPORT_FILE_NAME`，只用英文字母、数字、下划线和连字符。保留文件名即可保持原网址。

```org
* TODO 文章标题 :Reading:
:PROPERTIES:
:EXPORT_FILE_NAME: my_first_post
:END:

** 第一节

正文
```

推送到 `source` 后，Actions 全量构建所有一级 `DONE` 文章，包括已归档文章。修改正文后直接推送即可更新。改回 TODO 会在下次成功部署时撤下文章。

文章插图放在 `source` 的 `images/` 下，例如 `[[file:images/my_first_post/example.png]]`。只有已发布文章引用的插图会复制到网站的 `images/`。旧的 `/static/segment_tree/tree.png` 保留供历史链接使用。构建时禁用 Babel，绘图等代码块需要先在本地生成并保存结果。

部署成功后，机器人在原提交上补齐首次发布日期（上海时间）并添加 Org 原生的 `ARCHIVE` 标签。已有日期保持不变。下次写作前用 `git pull --ff-only` 同步。若部署期间出现新提交，机器人不会强推，下一次成功运行会补齐标签。

## 本地预览

安装 Emacs（建议 29 或更高版本），可选安装 htmlize 用于代码高亮。在仓库根目录执行以下命令。

```sh
git fetch origin master:refs/remotes/origin/master
emacs --batch -l publish.el -f harumi/blog-export
python3 -m http.server 8000 --bind 127.0.0.1 --directory public
```

打开 <http://127.0.0.1:8000/>。每次构建都会清空并重新生成 `public/`，不会修改 Org 文件。

## 首次启用 GitHub Pages

1. 在 Settings → Pages → Build and deployment 选择 GitHub Actions。
2. 在 Settings → Environments → github-pages 检查部署分支限制，允许 `source`。确保分支规则允许 Actions 更新 `master` 并向 `source` 写回 `blog.org`。
3. 执行 `git push -u origin source`。在 Actions 中检查 build、deploy 和 archive。若先推送再配置，可在设置完成后重新运行工作流。

只有 `public/` 会上传为 Pages artifact。部署使用仓库自带的 GITHUB_TOKEN，无需跨仓库密钥。
