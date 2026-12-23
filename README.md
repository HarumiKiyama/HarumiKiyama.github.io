# Harumi's Chapel

在 `source` 分支编辑 `blog.org` 和 `about_me.org`。这个仓库公开，草稿也能在 GitHub 阅读。`source` 与 `master` 的提交历史独立，无需合并。

推送到 `source` 时，`deploy.yml` 通过 `workflow_dispatch` 触发 `master` 上的 `pages.yml`。后者在构建开始时读取最新的 `source`，将同一份构建产物提交到 `master` 并部署到 Pages。产物相同时跳过提交。工作流使用 `GITHUB_TOKEN` 回写分支，不会再次触发推送流程。

网站样式、脚本和公共图标在 `master` 的 `css/`、`scripts/` 和 `static/` 中维护。直接推送到 `master` 时，`pages.yml` 只运行 deploy，发布最新的静态站点，跳过 Emacs 构建和文章归档。`.github/` 在同步时保留。其余目录和文件由构建生成，请勿直接编辑。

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
2. 在 Settings → Environments → github-pages 仅允许 `master` 部署。确保分支规则允许 Actions 更新 `master` 并向 `source` 写回 `blog.org`。
3. 先将 `.github/workflows/pages.yml` 推送到默认分支 `master`，再将 `.github/workflows/deploy.yml` 推送到 `source`。
4. 在 Actions 中查看 `Publish blog` 的 build、deploy 和 archive。若需手动重发，在该工作流选择 Run workflow，分支选 `master`。

`Request blog publication` 成功仅表示触发请求已被接受。只有 `public/` 会上传为 Pages artifact。触发和部署均使用仓库自带的 GITHUB_TOKEN。
