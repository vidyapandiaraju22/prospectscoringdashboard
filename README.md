# Prospect scoring dashboard

A small [Shiny](https://shiny.posit.co/) app that turns the prospect scoring
rubric into a form. You pick an option for each of the six dimensions, and it
returns a weighted score, a tier, and a breakdown showing where the points were
won and lost. Scored prospects accumulate in a table you can export to CSV.

The rubric itself lives in a spreadsheet, not in the code — so anyone can adjust
point values without touching R.

---

## What you need

| | |
|---|---|
| **R** | 4.1 or newer — [cran.r-project.org](https://cran.r-project.org/) |
| **RStudio** | [posit.co/download/rstudio-desktop](https://posit.co/download/rstudio-desktop/) (optional, but assumed below) |
| **Packages** | `shiny`, `ggplot2`, `readxl` |
| **The workbook** | `Draft scoring model.xlsx`, or whatever you've named your copy |

Install R first, then RStudio. Install the packages once, from the R console:

```r
install.packages(c("shiny", "ggplot2", "readxl"))
```

---

## Getting the code

**With Git**, from a terminal:

```bash
git clone https://github.com/<user>/<repo>.git
cd <repo>
```

**Without Git**, click the green **Code** button on the repo page, choose
**Download ZIP**, and unzip it somewhere you'll find again.

---

## Running it

1. Put the scoring workbook in the same folder as `app.R`.
2. Open `app.R` in RStudio.
3. Set `RUBRIC_XLSX` near the top of the script to match your filename
   exactly — spaces, parentheses, capitalization and all:

   ```r
   RUBRIC_XLSX <- "Draft scoring model.xlsx"
   ```

   Not sure of the exact name? Run `list.files()` in the console and copy it
   out of the output.
4. Click **Run App** in the toolbar. The app opens in a viewer pane or browser
   window.

If you'd rather leave the workbook elsewhere, give an absolute path with
**forward slashes** — R reads a backslash as an escape character, so a pasted
Windows path won't work:

```r
RUBRIC_XLSX <- "C:/Users/you/Documents/Draft scoring model.xlsx"
```

Running `file.choose()` in the console opens a file picker and prints a
correctly formatted path you can paste in.

**Check which rubric loaded.** Small grey text under the Download button names
the source. If it reads `embedded copy (workbook not found)`, the path didn't
resolve and you're scoring against the fallback rubric baked into the script,
not your live spreadsheet.

---

## How scoring works

Six dimensions, each option worth 0–10 points, each dimension carrying a weight:

| Dimension | Weight | Max contribution |
|---|---:|---:|
| Call volume | 5 | 50 |
| Menu architecture | 4 | 40 |
| Service model | 4 | 40 |
| Trigger | 3 | 30 |
| Tech stack fit | 3 | 30 |
| Unit count | 2 | 20 |
| **Total** | **21** | **210** |

Score = Σ (points × weight), reported against a 210-point ceiling and as a
percentage. A prospect with high call volume (8), a bounded build-your-own menu
(8), ordering plus catering (10), incumbent AI churn (10), Toast (10), and 10–24
units (8) scores 188/210, or 90%.

The chart plots each dimension's weighted points against its ceiling. This
matters more than the headline number: 21 points lost on tech stack fit is a
different problem from 21 lost on call volume.

---

## Changing things

**Point values and options** — edit the `Scoring model` tab of the workbook and
reload the app. Add or remove options freely; the dropdowns rebuild from
whatever's in the sheet. Renaming a *dimension* requires a matching rename in
`WEIGHTS`, since the two are joined by name.

**Weights** — the defaults are set in `WEIGHTS` at the top of `app.R`. They're
also editable live under the collapsed **Weights** panel in the sidebar, which
is the faster way to test how sensitive a ranking is to the weighting. Live
edits are per-session and aren't saved.

**Tier cutoffs** — `TIERS` in `app.R`. These are placeholders (80 / 65 / 50) and
are not derived from the rubric. Calibrate them against accounts you already
have a view on before treating the label as a decision.

---

## Exporting

**Add to list** appends the current prospect, with every selection and the final
score, to a table sorted high to low. **Download CSV** exports it. The list is
held in memory for the session only — export before you close the app.

---

## A note on data

The scoring workbook may contain client or pipeline information. Keep it out of
the repo: a `.gitignore` with

```
*.xlsx
*.csv
```

lets people clone the app and supply their own copy of the rubric. The fallback
rubric embedded in `app.R` is there so the app still runs for someone who has no
workbook at all.

---

## When it doesn't work

**`there is no package called 'readxl'`** — the install step didn't run or
didn't finish. Re-run the `install.packages()` line and watch for errors.

**`cannot open file ... No such file or directory`** — path problem. Run
`file.exists(RUBRIC_XLSX)` in the console; if it returns `FALSE`, the string
doesn't match the file.

**Dropdowns appear but the score stays at 0** — a dimension name in the
spreadsheet doesn't match its key in `WEIGHTS`. Watch for trailing spaces; the
original tab is named `"Scoring model "` with one, which is why `RUBRIC_SHEET`
carries it too.

**`Run App` button missing** — the file has to be named `app.R` for RStudio to
recognize it as a Shiny app. Otherwise run `shiny::runApp()` from the console.
