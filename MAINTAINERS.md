# Maintenance

## CI and publishing

**Validate dotfiles** runs on pull requests and pushes to `main`. For work on `configs`, open a pull request or run the workflow manually. Enable `live` to check the published entry points and raw index without executing the downloaded scripts.

Run the isolated smoke checks locally:

```sh
python3 .github/checks/installer.py
```

```powershell
./.github/checks/installer.ps1
```

Both installers read the same [public repository index](https://raw.githubusercontent.com/divijg19/dotfiles/repository-index/repositories.json). The [publisher workflow](.github/workflows/repository-index.yml) refreshes it on a six-hour schedule and can be run manually on `main`. An invalid or failed refresh leaves the last good index in place.
