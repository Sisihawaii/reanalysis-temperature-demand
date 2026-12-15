# Chapter 3 Publication — Change Log

This file tracks all edits made to convert Chapter 3 from dissertation format to a standalone journal article.

---

## [1.0] — 2026-12-15

Tag `v1.0`, the release the paper describes, with all the changes below.

### 2026-12-15 — Release v1.0: data archive published, availability wording in the present tense

The Zenodo record was published on 2026-12-15 as version 1.0 (DOI 10.5281/zenodo.24982859; the concept DOI 10.5281/zenodo.24982858 resolves to the latest version). Its two files have the MD5 sums of the local zip and of the loose README, which is identical to `data/README.md`. The paper's availability statement and Appendix C and the README overview are now in the present tense, and Appendix C and the overview name release v1.0. `CITATION.cff` gained the version, the release date and the author's ORCID iD (validated against the CFF 1.2.0 schema). The README's 2026-12-14 test paragraph now compares the rebuilt paper with `paper.pdf` at the tested commit, because the availability wording has changed since. Paper rebuilt: 63 pages, no warnings, no Type 3 fonts; its text differs from the previous build only in the two availability passages. No result changed.

### 2026-12-14 — Release preparation: licence, data attribution, dataset citations

The ERA5-Land and ERA5 licence (CC BY 4.0) requires citing the Climate Data Store entries and a Copernicus notice in any public use. The paper now cites the CDS entries for ERA5-Land and ERA5 and NASA's record for the MERRA-2 collection M2I1NXASM, credits the NOAA Physical Sciences Laboratory for NARR, and carries the Copernicus notice in the availability statement. `data/README.md` gained a "Licences and attribution" section, re-synced into the Zenodo zip. The code is now under the MIT licence (`LICENSE`), except the archived preprocessing scripts, which were written for Roberts et al. (2022) and the dissertation; `README.md` has a new "Licence" section, and the Zenodo data will carry CC BY 4.0. Two absolute paths to the author's review files were removed from this changelog, and the author's HTML checklist is git-ignored. Later the same day, a `CITATION.cff` file (validated against the CFF 1.2.0 schema) gave the repository GitHub's "Cite this repository" button, with the working paper as the preferred citation, and `README.md` gained a "How to cite" section. A from-scratch test of commit `5daf237` on the public route (the Zenodo archive, the ERA5-Land files and the cleaned demand release; no cell-level files) reproduced every output and the paper (`README.md`, *Verification*). It showed that `README.md` and `data/README.md` did not say that script 08c reads the demand release in `data/later_period_raw/`; both now do, and `data/README.md` was re-synced into the Zenodo zip. No result changed.

### 2026-12-09 (later) — Calibration and repetition review: five wording fixes, about 1,300 words of duplication cut

The author asked for a review of the whole text for over- and understatement and for repeated explanations. Three reads (Claude's own, an independent calibration reviewer that checked about 350 quoted figures against the saved tables and CSVs, and an independent repetition reviewer) found no numerical mismatch, five calibration points and about 1,700 words of duplication. The author approved the five fixes and the recommended cuts; the judgment calls (prose that reads out table rows, the Conclusion's repetition of the Discussion's numbers and recommendations, moving the Diebold-Mariano bandwidth variants to a footnote, the overlap between the availability statement and Appendix C) are left for the journal's length limit. Wording only; no result changes. Snapshot before: scratchpad `rewrite/before7/`; diff `rewrite/paper_tex_calibration_cuts_2026-12-09.diff`.

- **Calibration.** Section 4.2 and Discussion: NARR and MERRA2 "effectively tied" outside the period → "show no consistent ordering ...: NARR leads in more BAs and tests, MERRA2 in two of the three regional means" (level-adjusted: NARR lower in 19 of 31, tests 8 to 4; new folds 17 of 31, 8 to 5). Section 4.5: the Spearman-0.55 relation is now "tends to be", not "is". Introduction: the NARR-favoring Western BAs are "three BAs, including the largest by area" (ranks 1, 5 and 7 of 15), not "among the largest". Conclusion: "significant ... in most balancing authorities" → "in 26 of 31 ... against NARR and 29 against MERRA2"; "a few BA-level exceptions, mostly in the West" → "exceptions concentrated in the West, where the cold-regime comparison is close to even" (8 to 6).
- **Repetition cut (keeping one full statement of each point).** The ERA5-benchmark rationale now appears in full only in Section 4.4 (the introduction and the Data bullet keep one clause each; the "cannot separate resolution, elevation adjustment, land masking and the land model" caveat stays in 4.4, the Discussion and the Conclusion). The Discussion no longer re-reads the coarsening numbers of 4.4; its population-surface point moved into caveat 2; the mechanisms paragraph ends in one sentence. The out-of-period design is described once (4.2), the Methods bullet is one line. "Does not show which product is closer to the truth" stays in Methods, the 4.3 design paragraph and the Discussion only. Section 4.4 lists the pipeline and the "less than 0.001" result once. The bootstrap paragraph no longer states the block-length result twice; the stability paragraph refers to Appendix Table 20 instead of reading it out. Section 4.1 and 4.3 no longer state the results of 4.3 and 4.5 ahead of them (forward references instead). The temperature-regime paragraph gives the common-reference rationale once and compresses the 100/200-hour sensitivity; the 5 percent-tail paragraph is folded in. The Data section points to Appendix C for the NARR timing correction and the 2019–2020 rebuild checks instead of repeating them; the reconstruction details in 4.3 and 4.5 likewise. The Western paragraph no longer restates 4.1's counts or frames the check as exploratory twice. The lagged specification is built once in 4.5 and the footnote keeps only the equation. The marginal weather contribution is defined once (4.5; the Methods bullet is gone); the spline-check lead-in is gone; the "other variables could rank the products differently" caveat appears once (caveat 1, merged with the former last caveat; the recommendations paragraph lost its version); the Diebold-Mariano rationale is given in Methods only; the capacity-payment caveats are listed once. Ten sentences that restated the previous sentence were deleted (Methods 2.1 and 2.2, Data 3.1, 4.2 twice, 4.3, 4.5 three times). New labels `sec:metrics` and `sec:demand_data` carry the cross-references.
- **Two numbers now have a saved source.** `09_additional_figures.R` writes `output/tables/perturbation_ba_intervals.csv` (the BA-level ERA5-Land-minus-other differences with their 95% percentile intervals over the 300 weekly-block draws, 31 BAs × summer/peak × NARR/MERRA2; summer: 28 of 31 vs NARR and 31 of 31 vs MERRA2 exclude zero, as Section 4.3 says); rerun, figures unchanged in content (two PDFs differ by one or two bytes in the compressed creation-date object). New `10e_coarsening_temp_diff.R` (run_all.sh EXTRA after 10b; README) writes `coarsening_temp_diff.csv` and `coarsening_temp_diff_by_ba.csv`: the mean absolute hourly difference between each arm's BA-level temperature and the ERA5-Land series of the aligned sample is 0.027/0.070 °C (East, 0.3°/0.5°), 0.100/0.365 (West) and 0.023/0.056 (ERCOT), the "0.03 to 0.37 °C" of Section 4.4; the native control differs by at most 0.004 °C in any BA.
- **Compiled:** 63 pages (from 66), no over- or underfull boxes, no undefined references, no Type 3 fonts, JEL codes on page 1. Main text about 11,500 words by the comment-safe count (12,760 before). Table 4 now sits on the same page as Table 3, before Figure 2.

### 2026-12-09 — Twelfth Codex review (2026-12-08): interpretation bounded, two numbers corrected

Review file: `Chapter3_Publication_Review_2026-12-08_Twelfth_Pass_for_Claude.md`, not part of the repository. It found no implementation error; it asked for three corrections of interpretation and wording and two small numerical edits. All its numerical claims were checked against the saved outputs and are right. Wording only; no script was rerun. Snapshot before: scratchpad `rewrite/before6/`; diff `rewrite/paper_tex_twelfth_review_2026-12-09.diff`.

- **Resolution claim bounded (item 1).** The ERA5 benchmark shows that most of ERA5-Land's advantage over NARR is already present in its parent product; it does not show that resolution contributes nothing, because ERA5-Land differs from ERA5 by a package (finer grid, elevation adjustment, land-only coverage, offline land model) that the comparison does not vary separately. Abstract: "is not due to grid resolution: coarsening ... barely changes the fit, and ERA5 ... keeps most of the advantage" → "The lead persists in 2019–2020 and after coarsening ERA5-Land's output grid; ERA5, the coarser reanalysis it derives from, retains most of the advantage" (abstract 142 words; "for electricity demand" restored in the last sentence). Introduction, Section 4.4 (now "ERA5 as a parent-product benchmark"), Discussion and Conclusion: "separates the two parts" → "compares ERA5-Land with the product it is derived from"; "the land rerun accounts for about a sixth ... a third" → "in descriptive terms, the increment associated with ERA5-Land is about a sixth ... these shares describe the observed RMSE gaps and do not identify the contribution of any one component"; "confirms that averaging keeps information the 31 km product never had" → "is consistent with useful differences from the parent product ... surviving the averaging"; "isolates the land rerun from the ERA5 system" → "measures the increment associated with the ERA5-Land product but cannot separate resolution, elevation adjustment, land masking and the land model within that increment".
- **Why ERA5 is not a fourth product, restated as design scope (item 1).** The two reasons added on 2026-12-08 ("counting both would count the same reanalysis system twice"; "ERA5-Land, not ERA5, is the ECMWF product designed for land applications, what a researcher would pick") are replaced, in the introduction and Section 4.4, by: the main comparison is designed as a contrast of three independent reanalysis systems, one each from ECMWF, NCEP and NASA; ERA5 belongs to the same system as ERA5-Land and is its input, so it serves as a benchmark for interpreting ERA5-Land's result. The Data bullet says "a benchmark for interpreting ERA5-Land's result". The recommendation in the Discussion and the Conclusion now reads "ERA5-Land is the preferred dataset among the three products compared", with the note that its parent ERA5 is nearly tied on Western regional mean RMSE and 2 to 7% behind in the East and ERCOT.
- **Terrain regression treated as exploratory (item 2).** "A BA-level regression supports the second [explanation]" → "An exploratory BA-level check is more consistent with the second than with the first, without identifying either"; "relief has no effect" → "the relief coefficient is small and imprecise (−0.5 percentage points per 100 m of relief, standard error 2.5, so that neither a zero nor a sizable effect is excluded)" (from `terrain_regressions.csv`: −0.00463 per m, HC3 SE 0.0249); "the Western exceptions line up with region size, not with terrain" → "This exploratory association is consistent with spatial aggregation reducing the differences between products, but with 15 regions it does not identify that mechanism, cannot rule out a role for terrain, and may reflect climate, demand composition or the construction of the consolidated regions". Conclusion: "the smaller Western leads are associated with larger region area and show no detectable association with terrain relief".
- **Percentage denominator (item 3).** Section 4.2, direct forecasts in ERCOT: `later_summary.csv` gives 100 × (RMSE_NARR / RMSE_MERRA2 − 1) = 6.69, so "MERRA2's RMSE is 6.7% lower" → "NARR's RMSE is 6.7% higher" (MERRA2's is 6.3% lower).
- **Summer spreads before rounding (item 4).** Section 4.3: the +1 °C West and ERCOT spreads were differences of rounded responses (0.36, 0.62); from `perturbation_summary.csv` they are 0.366 and 0.625 → "0.37" and "0.63", with "the spreads are computed before rounding" added. ERCOT now matches the 0.63 baseline contrast of Table 11. Discussion: "under the baseline specification" added before "ERA5-Land implies the largest summer response in the East and ERCOT, and NARR in the West".
- **Not changed:** the release steps (item 5) are already in `SUBMISSION_TODO.md`; the Table 10 caption keeps "diagnostic" (no script rerun); the terrain code and outputs stay as they are, as the review suggests.
- **Compiled:** 66 pages (the appendix moves down one page from Appendix A on; Table 10 stays on page 33 and the Discussion on page 40), no over- or underfull boxes, no undefined references, no Type 3 fonts, JEL codes on page 1.
- **README.md:** the "ERA5 against ERA5-Land" paragraph restates the design-scope reason and the descriptive wording of the shares.

### 2026-12-08 (later) — The ERA5 diagnostic explained in plain words

The author could not follow the abstract's ERA5 sentence and asked that the paper say clearly that ERA5 is a diagnostic, not a fourth comparison product, and why. Wording only; no number changes.

- **Abstract:** the sentence "The lead persists in 2019–2020, survives block-averaging and is largely shared by ERA5 at 31 km: it reflects the ERA5 system, not output-grid resolution" became "The lead persists in 2019–2020 and is not due to grid resolution: coarsening ERA5-Land's output barely changes the fit, and ERA5, the coarser reanalysis it derives from, keeps most of the advantage." To stay within 150 words, "the choice among products" → "the choice of product", the Diebold-Mariano clause was shortened to "significantly so in 26 of 31 by Diebold-Mariano tests", and the last sentence lost "for electricity demand". The abstract is 148 words (149 by `pdftotext`, which splits "+2°C").
- **Data, Section 3.1:** the ERA5-Land bullet now says that ERA5-Land is derived from ERA5 (31 km) by rerunning the land-surface model at 9 km with ERA5's atmospheric fields as input, and that Section 4.4 uses ERA5 itself as a diagnostic of where the advantage comes from, not as a fourth product.
- **Introduction:** the design sentence explains the ERA5 run as "a second diagnostic" and gives the two reasons ERA5 is not a candidate product: it is not independent of ERA5-Land, so counting both would count the same reanalysis system twice, and ERA5-Land, not ERA5, is the ECMWF product designed for land applications (Muñoz-Sabater et al. 2021). The results sentence says ERA5 "the coarser parent reanalysis" retains most of the advantage and that most of it "is already present in ERA5, that is, in the ECMWF model, observations and data assimilation that the two products share".
- **Section 4.4:** the paragraph is retitled "ERA5 as a diagnostic", states the question the ERA5 run answers that block-averaging cannot, says "ERA5 enters the paper only in this role", gives the two reasons, and is split so that the results start a new paragraph at "Table 10 reports the results". "The rest is the ERA5 system" → "the rest is already present in ERA5".
- **Discussion and Conclusion:** "ERA5 itself, at 31 km" → "ERA5, the coarser parent reanalysis from which ERA5-Land is derived" / "used here only as a diagnostic"; "the ERA5 system" → "the parent reanalysis" / "the ECMWF system that the two products share"; "the comparison with ERA5" → "the diagnostic comparison with ERA5".
- **Table 10 caption** (written by `10d_era5_vs_era5land.R`): "whose fields force ERA5-Land" → "from which ERA5-Land is derived; it serves as a diagnostic, not as a fourth candidate product". The script was rerun (log `logs/10d_era5_vs_era5land_2026-12-08.log`): the rebuilt BA series equals the archive, both result CSVs are byte-identical to the previous run, and the table file differs only in the caption line.
- **README.md:** the running-order line of 10d and the "ERA5 against ERA5-Land" paragraph say the same.
- **Compiled:** 65 pages (one more than before: the Data bullet and Section 4.4 grew, and everything from page 6 on moves down one page; Table 10 is on page 33, the Discussion starts on page 40, Appendix C on page 63), no over- or underfull boxes, no undefined references, no Type 3 fonts, JEL codes on page 1. The main text grew by about 300 words.

The author reserved the DOI of the data record on Zenodo (**10.5281/zenodo.24982859**; a draft that is not yet published, so the DOI does not resolve yet) and sent it. The placeholders are filled in.

- **Paper:** "Code and data availability" now reads "will be archived on Zenodo (`\url{https://doi.org/10.5281/zenodo.24982859}`)" in place of "(DOI to be added)". The future tense stays until the record is published and the repository is public (`SUBMISSION_TODO.md`). Recompiled: 64 pages, no over- or underfull boxes, no undefined references, JEL codes on page 1, float and section pages unchanged.
- **Package:** `README.md` (Overview sentence and the "Replication package" table) and `data/README.md` ("Layout" table, `ba_inputs/` row) link the DOI. `data/README.md` was re-synced into the Zenodo zip and the loose copy beside it (both `cmp`-identical to the repository copy; `unzip -t` clean; still 45 entries, 309 MB). The manifest lists only the 39 data files, so it is unchanged.

### 2026-12-07 (later) — The three checks added to the paper and to the replication package

The author asked whether adding all three would be the most beneficial case; it is, so they are in. The exploratory scripts became numbered scripts and their outputs moved to `output/tables/`; `code/exploratory/` and `output/exploratory/` are gone.

- **Scripts.** `08c_common_mask.R` (RMSE now fold-averaged as in script 03, so its all-hours rows reproduce `cv_results_all.csv` to 4e-16, which the script checks; skips itself with a note when the demand release is absent), `08d_terrain_regression.R` (pooled regressions on East and West only), `10d_era5_vs_era5land.R` (builds the BA series from `data/era5_0p25/` and saves it to `data/ba_inputs/weather_era5_0p25.RDS`, 18 MB, or reads the archived file; when both exist they must agree; writes `table_era5_vs_era5land.tex`) and `10d_download_era5_0p25.py`. `run_all.sh`: 08c in the core list, 10d and 08d in the extra list (08d after 10b, whose coarsening results it reads). Numbers identical to the exploratory runs (10d: every column; 08d: every file; 08c: the mask shares, counts and DM tests, with the regional mean differences now −9.8/−3.4/−17.7% on all hours and −10.5/−3.5/−18.0% on the strict mask).
- **Data.** `data/terrain/etopo2022_60s_conus.tif` (19 MB) and `data/ba_inputs/weather_era5_0p25.RDS` (18 MB) were added to the Zenodo zip with their SHA-256 lines in the manifest and the updated `data/README.md` (now 39 data files, 405 MB, 309 MB zipped; the two entries and the manifest verified after zipping); `data/era5_0p25/` (1.0 GB, optional) documented. `data/README.md` and the README (tree, replication table, running order, three new sections) updated.
- **Paper.** Abstract: "The lead persists in 2019–2020, survives block-averaging and is largely shared by ERA5 at 31 km: it reflects the ERA5 system, not output-grid resolution" (146 words). Introduction: the ERA5 pipeline sentence, the ERA5 result and the "among the largest by area" clause. Section 4.4: new paragraph "ERA5 itself" with the design, the results, the sixth/third/none accounting, the coarsened-ERA5-Land-beats-ERA5 point and two qualifications (land-sea cells; ERA5 and ERA5-Land are not independent), and Table 10 `table_era5_vs_era5land.tex`. Section 4.5: paragraph "Imputed demand hours". Discussion: the ERA5 result in the first paragraph; the "plausible but untested" sentences replaced by the terrain regression (relief unrelated, Spearman −0.05; area 0.63, p = 0.01; 4.0 points per log unit of area; four of the five largest Western regions among the five smallest leads); the mechanisms paragraph now ends with the ERA5 comparison. Conclusion: ERA5 retains most of the advantage; the Western exceptions are the largest regions; the imputed hours do not matter. Availability statement and Appendix C (new paragraph "ERA5, elevation and imputation inputs"; archived materials) updated; `\label{sec:discussion}` added; references gain `etopo22` (NOAA NCEI, ETOPO 2022, DOI 10.25921/fd45-gt74); `hersbach20` now cited in the text.
- **Compiled.** 64 pages (61 before), no undefined references, JEL codes on page 1, no Type 3 fonts; Table 10 sits on page 32 at the end of Section 4.4.

### 2026-12-07 — Three optional checks run (results only; the paper is unchanged)

The author asked how the three optional items of the 2026-12-04 checklist turn out and whether they would help at the target journal. Scripts are in `code/exploratory/` (with a README), outputs in `output/exploratory/` (git-ignored); none is called by `run_all.sh` and no table or figure of the paper depends on them. Weather model, leave-one-year-out, Diebold-Mariano with weekly blocks, as in Sections 4.1 and 4.4.

- **ERA5 at 31 km against ERA5-Land** (`era5_0p25_download.py`, `era5_0p25_vs_era5land.R`; 36 monthly files of hourly ERA5 2 m temperature on the 0.25° grid, 1.0 GB, downloaded from the CDS in about an hour; processed with the ERA5-Land code path of `code/later_period/3_build_weather.R`, 13,554 populated cells, 815,424 BA-hours, built in under a minute). Regional mean RMSE, ERA5 vs ERA5-Land: East +1.9% (ERA5 lower in 6 of 15 BAs; ERA5-Land significantly better in 6, ERA5 in 2), West 0.0% (ERA5 lower in 10 of 15; ERA5-Land significantly better in 2, ERA5 in 0), ERCOT +7.0% (ERA5-Land significantly better). ERA5 vs NARR: −8.1% East (ERA5-Land −9.8%), −3.4% West (−3.4%), −11.9% ERCOT (−17.7%), lower in 15, 13 and 1 BAs, significantly in 12, 9 and 1 (NARR significantly better in 1 Western BA, BA 7). ERA5 vs MERRA2: −10.1/−6.1/−13.2%, lower in all 31 BAs, significantly in 29. So most of ERA5-Land's advantage is already in ERA5 at 31 km: the 9 km land rerun accounts for about a sixth of the ERA5-Land–NARR gap in the East, a third in ERCOT and nothing in the West. The block-averaged ERA5-Land at 0.3° (East mean RMSE 0.0628) stays below ERA5 at 0.25° (0.0641): averaging the 9 km output keeps information that the 31 km product never had. ERA5 is on average 0.15 to 0.32 °C warmer than ERA5-Land at the BA level, with a mean absolute difference of 0.65 to 0.89 °C.
- **Common mask on non-imputed demand hours** (`common_mask_check.R`; `category` of the constituent balancing authorities in release_2019_Oct of Ruggles et al. 2020; twelve generation-only constituents have no demand file). Hours with at least one imputed constituent: 3.0% of the sample in the East (BA range 0.0 to 13.1%), 4.4% in the West (0.0 to 15.0%), 0.9% in ERCOT; the imputed constituents carry 1.2 to 2.8% of the regions' demand on average. On the strict mask (no imputed constituent) the regional mean ERA5-Land vs NARR RMSE differences are −10.5/−3.4/−18.1% against −9.7/−3.4/−17.7% on all hours, with the models re-estimated on the masked hours −10.5/−3.3/−18.1%; counts unchanged (East 15 of 15 lower, 15 significant; West 12 of 15, 10 significant; ERCOT significant). ERA5-Land vs MERRA2 and NARR vs MERRA2 likewise. The one BA where imputation matters is West BA 12 (15% of hours): its ERA5-Land lead goes from −3.7% to −2.2% on the mask and +0.5% re-estimated.
- **Terrain regression** (`terrain_regression.R`; ETOPO 2022 one-arc-minute elevation, CONUS crop saved from NOAA's GeoTIFF with `/vsicurl/`, and the SEDAC population grid; per region: population-weighted mean and SD of elevation, population-weighted sub-grid relief = SD of elevation within 0.1°, 0.3° and 0.5° blocks, area in NAD83 Conus Albers). Western regions are far rougher (population-weighted 0.3° relief 139 m on average, 44 to 238, against 26 m in the East), but within the West the ERA5-Land vs NARR RMSE difference is unrelated to relief (Spearman −0.05, n = 15; −0.21 and −0.17 at 0.1° and 0.5°; elevation SD 0.16) and related to region area (0.63, p = 0.01): in a regression on relief and log area, relief has no effect and the lead shrinks by 4.0 percentage points per log unit of area (HC3 p = 0.004, adjusted R² 0.31); four of the five largest Western regions (10, 15, 11, 5) are among the five with the smallest leads, and the three that favor NARR (10, 5, 7) rank first, fifth and seventh by area. The East shows nothing (n = 15). Pooled East and West with a region effect, relief again has no effect. The 0.3° coarsening loss is unrelated to relief within either region. The data therefore do not support the terrain explanation the Discussion calls "plausible but untested"; they support the aggregation explanation it names next to it.
- **Journal value, as reported to the author.** The ERA5 comparison answers the mechanism question a referee would ask after the coarsening test and would replace the 0.5° arm's detail in Section 4.4 (one paragraph plus rows in Table 9, a sentence in the abstract and Discussion); the mask check is a one-sentence footnote in 4.5; the terrain result replaces the "plausible but untested" sentence with the finding. Nothing added to the paper yet; the author decides.
- **Side issues.** NOAA's ETOPO netCDF URLs returned 404 or a truncated file; the GeoTIFF read remotely through GDAL and cropped works. `terra::extract` with exact coverage fractions on the detailed HIFLD-derived polygons at 1.8 km took over half an hour and was replaced by cell-centre extraction (0.2 min). `output/exploratory/` added to `.gitignore`.

### 2026-12-04 — Pre-send fixes (first four items of the author's checklist)

The author asked for a list of things to do before sending the paper out again, then for its first four items. No number changed and no script was rerun.

- **Discussion pointer.** "the coarsening test below" is now "the coarsening test of Section 4.4"; the test precedes the Discussion.
- **Abstract within 150 words.** 143 words (145 if "4 GW" and "2.5 GW" count as two words each), from 166, for The Energy Journal's limit. Cuts: "Gridded" dropped; "three products" and "so that only the temperature input differs" dropped (the same model fed three inputs says it); "in 26 of 31 balancing authorities" → "in 26 of the 31"; the two warming-response sentences recast ("The implied warming response also differs: at +2 °C, the ERA5-Land- and NARR-based models' increases in coincident Eastern peak demand are 4 GW apart. A better-fitting lagged specification narrows this to 2.5 GW but makes MERRA2's response the largest, widening the range across products."). The RMSE and Diebold-Mariano statements adopted on 2026-12-02 are kept separate.
- **PDF metadata.** `\hypersetup` now sets `pdftitle`, `pdfauthor` and `pdfkeywords`; `pdfinfo` had shown empty Title and Author fields.
- **No bitmap fonts.** `\usepackage[T1]{fontenc}` and `\usepackage{lmodern}` added to the preamble (`cm-super` is not installed on this TinyTeX and is not needed). `pdffonts` reports no Type 3 fonts, against three before (the title footnote asterisk and the list bullets). With T1 encoding the accented names in the references (Agustí-Panareda, Rodríguez-Fernández) are single glyphs, so they now copy and search correctly.
- **Verified.** 61 pages, no over- or underfull boxes, no undefined references, JEL codes on page 1, every section and float label on the same page as before. The extracted text differs only in the abstract, the Discussion sentence and extraction artefacts (bullets, accents, math spacing). A dictionary check and a repeated-word scan of `paper.tex` found nothing. Snapshot of the previous version: scratchpad `rewrite/before3/`; diff `rewrite/paper_tex_presend_2026-12-04.diff`. The remaining checklist items are in `SUBMISSION_TODO.md`, section 1d.

### 2026-12-01 — Response-specification paragraph rewritten (author's read-through)

The author found the Section 4.5 paragraph on the temperature-response specification confusing: it answered several questions in one run of numbers without saying what was being tested, and it did not say what the check means for the paper's claims. The paragraph is rewritten around two questions, with the same table and the same numbers:

- **What is tested and why.** The lagged form adds the mean cooling and heating degree hours of the preceding 24 hours to the baseline (built per product from the same BA-level hourly degree hours); the other three alternatives move the 18 °C threshold. The lagged form is the one that matters because it fits far better (10–16% lower RMSE in the East and ERCOT, 4–10% in the West, in 29–31 of 31 BAs), so a change in the conclusions under it cannot be dismissed as the product of a weak alternative. Every row of the table applies one model identically to the three products, so each row remains a comparison of the temperature input alone.
- **Does the ranking by fit depend on the form?** ERA5-Land's lead does not. The order of the other two does, which the old paragraph did not say: NARR's RMSE is below MERRA2's in 24 of 31 BAs at baseline, MERRA2's below NARR's in 26 of 31 under the lagged form, which lowers MERRA2's Eastern RMSE by 16% against 13% for NARR and 12% for ERA5-Land (counts from `response_specification_by_ba.csv`; no rerun). The abstract's "the ranking by predictive fit is robust to the functional form" is accordingly now "ERA5-Land's lead in predictive fit is robust", and the Conclusion says NARR's narrow lead over MERRA2 reverses when the preceding day's exposure enters the model.
- **Does the warming contrast depend on the form?** The level increase under the lagged form (4.2 → 5.4% for ERA5-Land in the East) is a property of the model, not of the products. The sign of the ERA5-Land–NARR difference is unchanged in every region and every BA under both forms (larger with ERA5-Land in all 15 Eastern BAs and ERCOT, smaller in 11 of 15 Western BAs); its size shrinks to two-thirds in the East and less than half in ERCOT; MERRA2 moves from the middle to the largest response in the East and ERCOT, above ERA5-Land in all 15 Eastern BAs and ERCOT. The paragraph now states the robust results (ERA5-Land fits best; the products disagree about the warming response) and the non-robust ones (the size of the disagreement, which product is second), and notes that the gigawatt translation and bootstrap intervals are conditional on the baseline.
- **Dropped.** The sentence on the spread of the three mean responses (0.58 vs 0.50 etc.); the "better fit does not shrink every gap" point is kept in one sentence with the Spearman correlation of 0.55.

Later the same day, after the author asked how the lagged form is set up, whether the 4 GW figure names its products, and for the later-added sections to be readable by a reviewer:

- **Lagged form described.** Section 4.5 now says in words what the specification is (the current hour's two degree-hour terms kept; the mean cooling and heating degree hours over hours t−24 to t−1 added, built from the same BA-level series per product, each with its own coefficient; a hot afternoon raises demand directly and through the preceding day), with the equation in a footnote, and states the sample (the first UTC day of 2016 dropped from all five specifications, 26,278 hours per BA) and the data source (the perturbation intermediate, whose baseline reproduces Table 3's RMSE within 0.0004 per BA, verified).
- **Gigawatts under the lagged form.** `11d_response_specification.R` now also puts the hourly warming factors of the baseline and lag fits on the observed demand as 11b does (coincident peak window, annual maximum, summer energy; by year and mean of years), on its own hours, and writes `response_specification_gw.csv`; Table 10 gains a last column with the Eastern +2 °C peak-window contrast. Its baseline reproduces 11b's contrast (4.177 vs 4.180 GW). Under the lagged form the ERA5-Land–NARR contrast is 2.5 GW instead of 4.2 (annual maximum 2.6 instead of 4.4; summer energy 5.3 instead of 7.7 TWh), but MERRA2's implied increase becomes the largest, 6.7 GW above NARR's and 4.1 above ERA5-Land's, so the range across the three products widens from 4.2 to 6.7 GW. Rerun 4.4 min; the three previous CSVs byte-identical. The paper no longer says the gigawatt contrast "was not recomputed": Sections 4.3 and 4.5, the abstract, the Discussion and the Conclusion give the lagged-form figures, and the abstract says the range across products widens rather than only that the ERA5-Land–NARR difference shrinks.
- **4 GW sentence names the products.** Section 4.3: "Fitted with ERA5-Land rather than NARR, the same demand model thus implies an increase of Eastern peak demand that is larger by about 4 GW" (it had said "fitted with two different temperature products").
- **Signposting.** Section 4.2 is now organised as "Three views", "Forecasts" (result first, then the level-error explanation; "Eastern and Western margins are smaller than within 2016–2018", since ERCOT's is not), "Level-adjusted forecasts and extended cross-validation", "The pairs involving MERRA2", "Through December 2020"; Section 4.3 as "Design", "Responses by product", "Scale in gigawatts", "Estimation uncertainty", "Where the differences come from". Numbers unchanged.
- README: 11d description and outputs.
- **Table 10 without n.a. cells.** The author asked why the second panel had so many n.a. entries (the archived degree hours, thresholds 18, 17 and 16 °C, allow the 17 °C hinge to be shifted by one degree only and the 16 °C hinge and two-knot form not at all; filling them would need stage 1 of script 11 rerun with thresholds 15 and 14 °C from the cell-level files, about an hour and 28 GB of RAM, plus a rebuilt archive, for two more threshold rows of the kind that barely move the contrast). Decision: no recomputation. The second panel now shows the baseline and lagged forms only, every cell filled; the first panel keeps all five forms; the caption explains the omission and the text keeps the 17 °C hinge's +1 °C response (0.47 against 0.50 percentage points). `11d_response_specification.R` rerun for the table only; all four CSVs byte-identical.

### 2026-12-01 — Publication-readiness review of the text

The author asked for one more review of the wording (economic terms, clarity for field readers, over- and understatements, journal readiness). A full read, a check of about sixty quoted numbers against the tables and result files, and an independent referee-style read (29 items, each verified; two were wrong and dropped) found no numerical error. The author then said "all", and every item was applied:

- **Framing.** The Discussion no longer opens with the resolution ordering as "the main finding": the main finding is ERA5-Land's lead (every region, period and season), the ranking "coincides with" resolution, and the coarsening test shows that output-grid detail is not the main source. The Conclusion says the same. Abstract and Discussion say "output-grid resolution/detail" rather than "grid resolution" or "spatial detail", since the test does not rerun the land-surface model.
- **Over- and understatements.** Section 4.2: "In a true forecast, the advantage ... is clear in the East" → "In this chronological evaluation ... clear in ERCOT, present but less uniform in the East, where ERA5-Land has the lower RMSE in 12 of 15 BAs over the 18 months, significantly in 8, with PJM the one BA that significantly favors NARR, and small in the West" (`later_frozen_dm.csv`). NARR vs MERRA2: the direct forecasts still favor NARR (20 of 31 BAs, 13 against 3 significant, order reversed in ERCOT); the tie holds after level adjustment and in the new folds, and the leader is now named by region; "does not survive it" → "is not stable beyond it"; introduction "does not persist" → "largely disappears". Section 4.5: the Western ERA5-Land–NARR contrast widens slightly under the lag form (−0.09 → −0.13), now stated; "a better model" → "a better-fitting model". Section 4.1: the 4 GW sentence names the ERA5-Land- and NARR-based models. Introduction: one sentence on the lag-form result (2.5 GW; MERRA2 largest; range widens). Seasons paragraph: the advantage is largest in summer in every region (ERA5-Land below NARR by 14% in the Eastern summer against 8–10% in the other seasons; West 5% against 2–4%; ERCOT 29% against 11–18%), exceptions small and concentrated (two Eastern BA-seasons under 2%; most Western ones in BAs 5, 7 and 10; largest NARR lead 5%, West BA 5 in summer), from `seasonal_results.csv`. Spreads 0.37/0.63 → 0.36/0.62 (the displayed values); "0.4–0.6" → "about 0.4 to 0.6"; "a tenth to a fifth" → "an eighth to a fifth" (12–18% at both perturbations). The optimal-spline check is labelled in-sample adjusted R² (script 02b uses `summary(fit)$adj.r.squared`) and the 375-combination check "in sample and descriptively".
- **Terms.** "goodness of fit" → out-of-sample prediction accuracy; "seasonal decomposition" → errors by season; "practical significance" → economic magnitude; "sensitivity" reserved for robustness checks and "response" for the demand change (introduction, 2.1, 4.3, Discussion caveat, Table 6 caption via script 11); "Its lead persists" → "ERA5-Land's lead persists"; "22 GWh per hour"/"150 MWh per hour" → 22 GW/150 MW; "statistically significant under a block bootstrap" → "a difference whose block-bootstrap interval excludes zero". Abbreviations defined at first use (BAs, RMSE, HAC, SEDAC, CDS; "DM test" spelled out). ClimHDH written as a formula; the window weights w_t defined (share of the window's predicted baseline demand); the retransformation factor explained; coarsening deltas labelled "native minus coarsened"; the ERA5-Land–MERRA2 bootstrap intervals named by region; "varies 6.5% more" → standard deviation 6.5% larger (01c `sd_ratio_temp_resid`); the "5 to 20%" forward reference replaced by the regional means of 4.3 (up to 11 to 19%); "half in the West" → about half for every product (`later_frozen_summary.csv`, level share 0.51–0.53); the Western demand shifts named in a footnote (West 2 +14% in 2019 H1, West 6 +12% in 2019 H2, West 10 −10 to −21%, from `later_demand_changes.csv`).
- **Sample statement.** Section 2.2 now says the sample starts at local midnight on 1 January 2016 (05:00–08:00 UTC by time zone) and ends at 21:00 UTC on 31 December 2018 with no gaps within it, which reconciles the 26,294–26,297 hours per BA (verified from `all_data_aligned.RDS`: Eastern-time BAs 26,297, Central 26,296, Mountain 26,295, Pacific 26,294), the 815,165 total and the 26,278 hours of Section 4.5.
- **Structure and length.** New Appendix C "Reproduction checks and data details" takes the NARR timing-correction narrative (3.1), the rebuild validation detail (3.4), the perturbation reconstruction accuracy (4.3, 4.5) and the long part of the availability statement; each place keeps one sentence with a reference, and the availability statement is 200 words (was 485). Section 4.5's specification paragraph is split into four; the Conclusion into three, without repeating every abstract number; the "report sensitivity to the input dataset" recommendation appears twice (Discussion recommendations, with the Auffhammer–Aroonruengsawat citation, and Conclusion) instead of four times; Section 4.4 is retitled "Does output-grid resolution explain the gap?"; the regime exclusion rule is stated before the results that use it. The abstract is rewritten at about 155 words (The Energy Journal's limit is 150) in normal size; the 277-word version is in the snapshot.
- **Copy-editing.** "has the lower X than Y" → "has a lower X than Y"; "data is" → "data are"; "centre"/"levelled" → US spelling; "contiguous country"/"entire US"/"continental US" → "contiguous United States"; "percent" → "%" in the abstract; the comma-spliced caveat list → semicolons; "sf_id" out of the Figure 5 caption; `\date{\today}` → "December 2026". Tables 2 and 17 now use booktabs rules with the caption above, like the other tables (`01c_temp_comparison.R`, `06_summary_tables.R`: `booktabs = TRUE, caption.placement = "top"`); Table 6's caption says "responses" (`11_perturbation_analysis.R`). Reruns: 01c, 06 and stage 2 of 11 from the saved intermediate; every other output of the three scripts is byte-identical, six tables that differed only in their xtable date comment and three 01c figures (pixel-identical at 150 dpi) were kept at their previous bytes, and `perturbation_validation.csv` differs only in its run timestamp.
- **Verified, no change.** NARR "1979–present" (NOAA PSL serves NARR through October 2026); all counts, margins and intervals in Sections 4–6 match their tables; the one apparent inconsistency the independent read raised (the 815,165-hour total) is explained by the local-midnight start above.
- **Journal fit.** The Energy Journal's author instructions: abstract ≤150 words; manuscript ≤9,500 words or 25–35 pages including abstract, footnotes and references, appendices separate; single-anonymized review; data availability statement. Counts after this pass (LaTeX commands stripped, `\%` handled): abstract 155; main text Introduction–Conclusion about 12,100; availability statement 200; footnotes 150; references 1,200; captions a further 1,150. The counted parts total about 13,800 words against 9,500, so The Energy Journal would need roughly a third of the main text cut, which is the author's decision (noted in `SUBMISSION_TODO.md`). The main text is 200 words longer than before this pass: about 700 words moved to Appendix C, about 900 of clarification added.

Paper 61 pages (Appendix C on pp. 59–61), no warnings, JEL codes on page 1. Snapshot of the files before this pass in the scratchpad (`rewrite/before2/`), diffs `rewrite/paper_tex_review_2026-12-01.diff` and `rewrite/scripts_review_2026-12-01.diff`.

2026-12-02: the author found the abstract's "with RMSE 3 to 18% below NARR's, significantly so in 26 of 31" unclear (it ran a regional-average margin and a BA count together, and the trim had dropped the noun). Now: "its regional-average RMSE is 3 to 18% below NARR's, and Diebold-Mariano tests find its squared errors significantly lower in 26 of 31 balancing authorities." Abstract about 165 words.

### 2026-11-25 — Eleventh Codex review

The review (`Chapter3_Publication_Review_2026-11-25_Eleventh_Pass_for_Claude.md`, not part of the repository) found no material numerical error: it reproduced all 432 bootstrap summary rows from the saved draws, the BA-level interval counts (28 of 31 and 31 of 31), the coincident peak numbers (503.9 GW; +44.1, +39.9, +42.6 GW) and the lag-specification contrasts (0.499 → 0.328 and 1.034 → 0.683 percentage points). It asked for five scope corrections, all made and verified, and for the release work, which stays open in `SUBMISSION_TODO.md`:

- **Abstract.** "predicts demand best in every region" could be read as every BA (it is 28 of 31 by RMSE). Now: "has the lowest regional-average out-of-sample error in each of the three interconnects: its RMSE is 3 to 18 percent below NARR's, with significantly lower squared prediction errors in 26 of 31 balancing authorities". Still on page 1 with the JEL codes.
- **Section 4.3, gigawatt paragraph.** The sentence that a difference in model-implied peak load "is a difference in the capacity a planner would procure" overstated what the calculation establishes and conflicted with the paragraph's own qualification about reliability rules. Now: such differences could affect capacity planning, but translating them into procurement requires assumptions about reliability standards, reserve requirements, capacity accreditation and the applicable market. (The peak-window contrast is 4.18 GW, the annual-maximum contrast 4.43 GW; both unchanged.)
- **Section 4.3, bootstrap.** "the conclusions do not hinge on the block length" (added 2026-11-24) went beyond the one-, two- and four-week designs tested, and the quoted 4.6 was the one-week minimum only. Now: all 72 regional pairwise intervals exclude zero at each tested block length; the smallest estimate-to-SD ratio is 4.6 with one-week and 3.8 with four-week blocks (verified: 4.617, 4.487, 3.809); the checks support the signs under the tested resampling schemes and do not assess longer-lived dependence.
- **Section 4.4.** "output-grid resolution at the BA scale is not what separates the products" (added 2026-11-24) turned a small measured effect into a categorical explanation. Now: under this population-weighting procedure the model is insensitive to the output-grid detail the tested block averaging removes; the experiment does not identify the contributions of native model resolution, grid geometry or upstream modeling differences.
- **Section 4.2.** Demeaning "isolates the hour-to-hour errors that the temperature input governs" → "leaves the variation around that mean, in which the temperature input is one of several sources of error"; the level-adjusted results are "a complementary diagnostic of performance once the annual mean errors are removed", no longer "the ones comparable to the main analysis".

Paper 57 pages, no warnings. Open for release: the DOI placeholder, the Zenodo publication, a commit and tag of the submitted version (scripts 11c and 11d are still untracked), and the three Type 3 fonts if the journal objects.

### 2026-11-24 — Consistency review of methods, code and text

Five parallel read-only reviews (methods and data; out-of-sample and out-of-period results; warming responses; coarsening and robustness; the framing sections and cross-references) recomputed every number quoted in the paper from the output files and read the code against the text. No computed result was wrong and no method was misapplied; the findings were claims attached to the wrong quantity, counts resting on different criteria, and descriptions that were looser than the code. Changes, all verified against the outputs:

- **"A third smaller" attached to the right quantity.** The Discussion and Conclusion attached the lag-specification result to the 4 GW coincident-peak difference, which was never recomputed under that form; script 11d computes summer responses only. Both now say that the ERA5-Land–NARR difference in the Eastern summer response is a third smaller, and that the peak-window contrast was not recomputed; the abstract says "summer response".
- **Section 4.1: two "better" criteria made explicit.** The text's 28 of 31 counts BAs by fold-averaged RMSE; Table 4's "Better" column counts by the sign of the mean loss differential (29). They differ only for West BA 10, where both differences are below 0.1%. The text and the Table 4 caption (`06_summary_tables.R`) now say so.
- **Section 2.2.** The Diebold-Mariano description states the seven-day blocks (53 per year) and the bandwidth rule ⌊4(n/100)^{2/9}⌋: four blocks for the main sample, two to four in the shorter windows of Section 4.2 (the text had said "four weeks" throughout); Diebold and Mariano is now cited with `\citet`; the Methods list mentions the level-adjusted and extended-sample views of Section 4.2.
- **Section 3.** Alignment: the dropped hours are the last two UTC hours of 2018, which NARR lacks after the timing correction; the sample is about 26,300 hours per BA, 815,165 in all. The population surface is the same 0.27° block sum for every product and is interpolated to each grid rather than aggregated onto it (a disclosure, not a change). The calendar controls leave a fifth of the temperature variance in the East and ERCOT and an eighth in the West (the text had said a fifth everywhere); fitted CDH coefficients differ by 5 to 20% across products (the West's differ by 5–10%); NARR's residual SD is 6.5% larger; the mean differences are 0.38, 0.43 and 0.14 °C. The optimal-spline sentence notes that the tuning regressions were the Climate Model's and that the hour-of-day optimum sits at the grid's upper end in four BAs.
- **Section 4.2.** The raw-forecast tests are called nominal 5% tests and a sentence notes that they take each BA-year's level error as given, which is why the level-adjusted tests are the ones comparable to the main analysis; "relative RMSE gaps" correlate 0.79 (the script compares ratio gaps); the extended-window adjustment is within year and demand release; "every count changes by at most one" (true by construction) replaced by the informative bound on the Eastern margins.
- **Section 4.3.** "7.8 TWh per summer"; "model-implied" rather than "projected" peak load; a sentence on the block-length sensitivity (the interval widening has not levelled off at four weeks, but the headline differences are 6 to 19 bootstrap SDs from zero and the smallest of the 72 pairwise ratios is 4.6); the BA-level sentence names the exceptions; the Figure 12 caption says the dashed lines are the regional means of the differences (Table 19), not Table 6's means.
- **Section 4.4.** The coarsening changes the BA-level temperature series by only 0.03–0.07 °C (East), 0.10–0.37 °C (West) and 0.02–0.06 °C (ERCOT) on average, against 1.1–1.3 °C between products; the text now says so and states the inference as "the detail that block-averaging removes is largely averaged out again by the population weighting", rather than letting the small effect speak for resolution in general.
- **Section 4.5.** "In-sample adjusted R²" for the spline grid; the regime means are described as means over BAs with the BA counts (East cold 11 of 12, mild 15 of 15, hot 12 of 15; West cold 8 of 14, mild 13 of 15, hot 13 of 15); the Spearman 0.55 is defined (percentage RMSE reductions from the baseline) and is now computed by `11d_response_specification.R`, which writes `response_specification_fit_vs_contrast.csv`; Appendix Table 17 is now referenced from the seasons paragraph and the Discussion, and appendix Figure 6 from Section 4.1 (both had been shown but never cited).
- **Elsewhere.** The appendix R² figure captions describe both panels; the Conclusion says "a few BA-level exceptions, mostly in the West" (there are Eastern exceptions by season and regime); "a tenth to a fifth of the response" in both the abstract and the Discussion (the Discussion had "a quarter"); the availability statement counts two qualifications (the perturbation intermediate and the 2019–2020 NARR and MERRA2 series); Tables 11–12 define the Region column (`00b_ba_mapping.R`); SUBMISSION_TODO section numbers, the preprocessing README's Zenodo record (4116342 is v1.3; the concept record is 3517196) and this file's section numbers corrected.
- **Considered and not changed.** A pivot guard for `.lm.fit` in 11c (no draw was rank-deficient; adding it would require the two-hour bootstrap rerun to exercise); a formal multiple-testing adjustment for the Section 4.2 counts (stated as nominal tests instead; the main analysis already reports the Benjamini-Hochberg result); the 2026 references, whose metadata cannot be checked yet.

### 2026-11-23 to 2026-11-24 — Figures (author's read-through)

- **Figure 2 (out-of-sample RMSE by BA; Figure 4 in the compile of 2026-11-23) redesigned.** The Cleveland dot plot of the three products' RMSE showed the levels but not the effect. The figure now has two aligned panels for all 31 BAs (ERCOT included): A, the RMSE of the three datasets as before; B, ERA5-Land's RMSE relative to NARR's and to MERRA2's in percent, with a zero line, the regional values of the text as dashed lines, and the Diebold-Mariano result as filled (p < 0.05) or hollow symbols. Rows are sorted within each interconnect by the ERA5-Land–NARR difference, so the exceptions (three Western BAs) sit at the bottom. The design follows the usual guidance for many-category paired comparisons (sorted dot plots, a reference line, significance by symbol fill; see Kastellec and Leoni 2007, Gelman et al. 2002). Caption and the sentence pointing to the figure updated; `09_additional_figures.R` changed, its other figures pixel-identical.
- **Figure 6 (BA map): lighter, and verified.** The archived polygons are unions of fine population cells (1.5 million vertices in the East), which made the figure 4.6 MB. `07b_ba_map.R` now drops parts under 25 km² (0.05% of the area) and simplifies the outlines with a 1 km tolerance (0.002 in at print scale); the figure is 0.16 MB and the paper 1.2 MB instead of 5.3 MB. Each polygon's location was checked against the BA mapping of Tables 11 and 12 (e.g. PowerSouth in southern Alabama, PJM at 39°N 81°W, El Paso Electric in the Trans-Pecos, Bonneville in the Pacific Northwest): the polygon IDs are the sf_id numbers, as in the dissertation's maps.
- **New Figure 7: each region on its own.** `fig_ba_regions_each.pdf` shows every region alone (colored) against the outline of its interconnect, one panel per region with the number in the panel title, the layout of the dissertation's appendix maps; it removes any ambiguity about which number belongs to which shape. Later appendix figures renumber. Later the same day, at the author's request, the numbered overview map was dropped and the per-region figure became the BA map (Figure 6): `fig_ba_map_ids.pdf` deleted, `07b_ba_map.R` no longer computes label anchors or leader lines.
- **Figure 9 (temperature correlations) redesigned.** The heatmap printed 93 values between 0.978 and 0.996 on a colour scale, which was unreadable. It is now a dot plot with the three product pairs by BA, panel A as measured and panel B after the demand model's calendar controls are removed (the residualized correlations of Section 3.2, which carry the information: 0.91–0.99), rows sorted by the residualized ERA5-Land–NARR correlation. Section 3.2 now points to it. `01c_temp_comparison.R` changed; its CSV outputs byte-identical, its other figures pixel-identical.
- **Float placement fixed.** With `\floatpagefraction` raised to 0.75 on 2026-11-18 but `\topfraction` at its default 0.7, a float between 70% and 75% of the text height could be placed nowhere, and once one was deferred every later float queued behind it: in the compiles of 2026-11-23 Tables 5–10 and Figures 2–5 had drifted to after the references. The preamble now sets `\topfraction` 0.85, `\bottomfraction` 0.6 and `\textfraction` 0.1, so every float has a legal position.
- **Figure 2: x-axes aligned (2026-11-24).** Panel B's axis, tick labels and title sat 13 pt below panel A's: patchwork places the bottom axis of a plot whose strips are placed outside in a different row of the combined layout than one whose strips are inside. Both panels now use `strip.placement = "outside"`.
- **Taylor diagram removed (2026-11-24).** It was never referenced in the text, repeated the correlations of the correlation dot plot and the standard deviations of Table 2, and is unfamiliar to the paper's readers. `fig_taylor_diagram.pdf` deleted; the block dropped from `09_additional_figures.R`.
- **Warming responses by BA: the main-text figure replaced by two appendix figures (2026-11-24).** The former Figure 4 plotted the three products' responses along a BA axis, which read as a series and hid the cross-product differences that Section 4.3 is about. Appendix Figure 12 (`fig_perturbation_ba.pdf`) has the layout of Figure 2: panel A the three products' summer responses to +1 °C by BA; panels B and C ERA5-Land's response minus the other product's, for summer and for peak hours, with the regional equal-BA means as dashed lines and filled symbols where the BA's 95% percentile interval over the 300 weekly-block bootstrap draws of 11c excludes zero (BA-level intervals, computed in 09 from the saved draws). Appendix Figure 13 (`fig_perturbation_map.pdf`) shows the summer differences on the BA map. Section 4.3 now states the BA-level pattern: ERA5-Land's summer response exceeds NARR's in all 15 Eastern BAs and ERCOT and falls short of it in 11 of 15 Western BAs, exceeds MERRA2's in 30 of 31, and the intervals exclude zero for 28 of the 31 ERA5-Land–NARR and all 31 ERA5-Land–MERRA2 differences. The figure code moved from `11_perturbation_analysis.R` to `09_additional_figures.R`, which skips the two figures when 11 and 11c have not run (`run_all.sh all` runs it again after 11d); stage 2 of 11 was rerun, every output unchanged. The map helpers of `07b_ba_map.R` moved to `functions.R`. Main-text figures are now 1–4 and appendix figures 5–13; the figure numbers earlier in this section are those of the compile at the time (the BA map is now Figure 5, the correlation dot plot Figure 7).

### 2026-11-20 — Appendix map (author's read-through)

- **Figure 6 (consolidated BA regions).** The region numbers were placed at polygon centroids, which for ragged or multi-part regions fall near an edge or in another region's territory (East 8 appeared beside 11, the three Florida regions and West 9, 15, 2 and 5 overlapped). Each number now sits at the visual centre of its region, the centre of the largest circle inscribed in the region's largest part (`sf::st_inscribed_circle`), on a white label; `07b_ba_map.R` checks that every anchor lies inside its own region. The figure is saved at 9 × 4.2 in instead of 14 × 6 in, so that at text width the numbers print at about 7 pt rather than 4 pt. (2026-11-21) Five labels still collided or hid their region: the three Florida regions (East 13, 9, 2) have inscribed radii of 80–100 km, less than a label's width, and their labels sat on one another; East 3 touched 12's label; West 12's anchor is 115 km from 11's. The script now holds a short table of label displacements (`NUDGE_KM`): the Florida labels go off the peninsula into the Atlantic, joined to an anchor dot by a leader line, and East 3 and West 12 shift within their own shapes (a leader is drawn only when the moved label leaves its region).
- **Section 4.1: purpose of the MWh illustration (2026-11-23).** The sentence converting the Eastern RMSE gap (0.0068 log points) into 150 MWh per hour for a mean-sized BA read like the paper's measure of impact. It now says it only fixes the scale of the units for an average hour, and points to where the impact is measured: the larger gap in Eastern cold periods and Western extreme heat (Section 4.5) and the 4 GW difference in implied coincident peak demand under warming (Section 4.3). Numbers unchanged.
- **Section 2.1: the 18 °C hinge.** One sentence now says where the threshold comes from: Roberts et al. (2022) plot demand against temperature by season for each region and find U-shaped curves with a minimum near 18 °C, consistent with the 65 °F (18.3 °C) base of conventional degree-day statistics (Thom 1954, new reference), with a pointer to the hinge checks of Section 4.5.
- **Best-dataset map removed.** The second map coloured every region by the product with the highest in-sample adjusted R², which is ERA5-Land in all 30 regions, so the map carried no information beyond the text. `fig_ba_map_best_dataset.pdf` and its figure environment are deleted; `07b_ba_map.R` no longer reads `insample_results.RDS`. The appendix figures renumber (7–13); the text refers to them by reference only.
- **Specification check: fit of the alternatives made explicit.** Table 10 gains three columns with each specification's out-of-sample RMSE relative to the baseline's (mean of the three products, by region). Every alternative fits better than the baseline: the lag specification by 10–16% in the East and ERCOT and 4–10% in the West, in 29–31 of 31 BAs for each product; the lower hinges and the two-knot response by 1–6%. Section 4.5 now says so and draws the consequence: the smaller ERA5-Land–NARR contrast under the lag specification (0.33 vs. 0.50 points in the East) is not an artifact of a poorly fitting alternative. Better fit does not shrink every cross-product difference, though: the lag raises MERRA2's response most, the NARR–MERRA2 gap widens in the East and ERCOT, and the spread of the three products' mean responses widens in the East (0.58 vs. 0.50 points) while narrowing in the West and ERCOT and, relative to the larger responses, in every region; across BAs the product whose fit gains most from the added term is the one whose response rises most (Spearman 0.55 between the ERA5-Land–NARR difference in RMSE reductions and the change in the response contrast). The baseline is kept as the main specification for comparability with the published model. The abstract, discussion and conclusion now use the conventional wording: the 4 GW difference is statistically significant under a block bootstrap; the ranking of the products by predictive fit is robust to the functional form of the temperature response, the magnitude of the ERA5-Land–NARR difference in the warming response is sensitive to it (a third smaller under the lag specification). `11d_response_specification.R` rerun; its CSV outputs are unchanged.

### 2026-11-18 — Tenth-pass review: economic interpretation, uncertainty, specification checks, structure

The tenth review asked for a sharper economic estimand, uncertainty for the warming contrasts, a test of the temperature-response specification, an audit of the 2025 demand release, a reorganization around the out-of-sample and warming results, recent literature, and a public route to the warming results. All items are addressed; no result of the main analysis changes.

- **Economic interpretation (review item 1).** The abstract no longer states a dollar figure. The 4 GW is described as a difference in model-implied peak demand, now also computed coincidently: `11b_perturbation_gw.R` applies each BA's hourly warming factor to its observed demand and adds the BAs at the same UTC hour. Over the top 1% of hours of the observed Eastern sum (504 GW), +2 °C raises demand by 44.1 GW with ERA5-Land, 42.6 with MERRA2 and 39.9 with NARR; the Eastern maximum (529 GW) rises by 46.4, 44.7 and 42.0 GW; the ERA5-Land–NARR difference is 4.2 GW in the peak window and 4.4 GW at the maximum, and 4.07–4.47 GW in every single year. New `perturbation_coincident.csv` and Table 7 (`table_perturbation_gw.tex`). In the body, the $0.4 billion is called an illustrative capacity-payment equivalent at an assumed price, neither a capital cost nor a welfare loss, with PJM's price marked as one market's accredited-capacity price.
- **Demand footprint of the 2025 release (item 2).** `2_build_demand.R` now writes `later_demand_constituents.csv` (every constituent by release, with coverage, mean demand and zero share), asserts that `release_2020_Oct` provides all 54 constituents of the sample, and reports what the 2025 release changes: NSB (East BA 13, 49 MW, 0.5% of the BA) is absent and AEC is zero from September 2021 (outside the window). Script 12 reports the extended-window results without East BA 13: every count changes by at most one BA and no regional margin by more than 0.6 points. The primary window is unaffected. Stated in Section 4.2.
- **Later-period hierarchy (item 3).** Section 4.2 and Table 5 now lead with the chronological test (frozen 2016–2018 coefficients, errors as they are), add the 2019-only forecast (ERA5-Land lower RMSE than NARR in 23 of 31 BAs; −7.3% / −1.2% / −20.1%; DM 12 vs. 2, matching the review's recomputation), label the level adjustment as an ex post diagnostic, and treat the extended cross-validation as the complementary retrospective check. The forecasts are described as conditional on realized reanalysis weather. Denominator fixed: in ERCOT, NARR's RMSE is 4.8% higher than MERRA2's (not "MERRA2 4.8% lower").
- **Bootstrap intervals (item 4).** New `11c_perturbation_bootstrap.R`: a block bootstrap that resamples the three years in within-year calendar blocks of one week (300 draws; two- and four-week blocks with 150 draws each as sensitivity), with the same block assignment for all 31 BAs and three products, refits every BA × product Weather Model on the full-sample design (spline knots fixed) and recomputes the +1/+2 °C responses and the coincident peak-window change of 11b. With the full sample in place of a draw it reproduces script 11's responses and 11b's peak-window changes to 1e-8, and stops otherwise. Results: at +2 °C the ERA5-Land–NARR summer difference is 1.03 points in the East (95% interval 0.93–1.14), 1.29 in ERCOT (1.17–1.46) and −0.18 in the West (−0.23 to −0.12); the Eastern coincident peak-window contrast is 2.00 GW (1.78–2.30) at +1 °C and 4.18 GW (3.72–4.79) at +2 °C; none of the 72 pairwise intervals (three pairs, three regions, two shifts, four quantities) covers zero at any block length, and the longer blocks raise the bootstrap standard deviations by 6% and 12% on average. Outputs: `perturbation_bootstrap.csv`, Table 8 (`table_perturbation_bootstrap.tex`), the draws in `output/intermediate/` (not tracked). `CH3_BOOT_DRAWS` sets the number of weekly draws; `CH3_BOOT_SUMMARY_ONLY=1` rebuilds the summaries and the table from the saved draws. Runtime 1 h 51 min on 8 cores. Reported in Section 4.3, the abstract, discussion and conclusion; inference is conditional on the three study years.
- **Temperature-response specification (item 5).** New `11d_response_specification.R` refits the Weather Model with the preceding 24 hours' degree hours added, hinges at 17 and 16 °C, and a two-knot (16, 18 °C) response, on the same matched hours and splits, with cell-level degree hours from the intermediate. The fit ranking is unchanged (ERA5-Land 9.3–11.5% / 3.4–4.7% / 16.2–19.0% below NARR; lower in 28–29 of 31 BAs; DM 26–27 vs. 0). The warming contrasts are not fully robust: with lagged exposure the responses are larger (East +1 °C: 5.4 / 5.0 / 5.6% for ERA5-Land / NARR / MERRA2 against 4.2 / 3.7 / 3.9), the ERA5-Land–NARR difference keeps its sign but shrinks to two-thirds in the East (0.33 vs. 0.50 points) and to less than half in ERCOT (0.27 vs. 0.63), and MERRA2's response becomes the largest in the East and ERCOT. Reported in Section 4.5 (Table 10), the abstract, discussion and conclusion.
- **Residualized temperature comparison (item 7).** `01c_temp_comparison.R` correlates the products' temperature, CDH and HDH after removing the demand model's calendar controls (`temp_residual_correlations.csv`, `temp_residual_summary.csv`): the ERA5-Land–NARR correlation falls from 0.99 to 0.96 (East), 0.94 (West), 0.95 (ERCOT) for temperature and to 0.91–0.93 for CDH; about a fifth of the hourly temperature variance remains after the controls. One paragraph in Section 3.2.
- **Literature and contribution (item 6).** Carson and Yu (2026), Josephson et al. (2026), Nam and Seo (2026) and Staffell, Pfenninger and Johnson (2023) added, with bibliographic metadata checked through their DOIs. The introduction distinguishes station validation, input selection for forecasting, measurement-error research and outcome-based comparisons, places the paper in the last, and states that lower prediction error does not establish more accurate causal slopes; a new paragraph in Section 2.1 links measured exposure, fitted slopes and the warming-response functional. "The three products most used" became "three widely used products".
- **Structure (item 7).** Results now run: out-of-sample prediction (with in-sample fit in one paragraph), out-of-period validation, model-implied warming responses with their economic magnitude and bootstrap intervals, output-grid coarsening, robustness (response specification, spline degrees of freedom, seasons and extremes). Section 2.2 states that the primary comparison is out of sample. The BA-level in-sample tables and figures, the spline-grid figure and the temperature-regime figure moved to the appendix.
- **Replication route (item 8).** The Zenodo archive now also holds `data/perturbation/perturbation_ba_degree_hours.RDS`, the stage-1 intermediate of script 11 (88 MB, checksum in the manifest; 37 files, 272 MB zipped). `perturbation_intermediate()` in `00_setup.R` locates it (`output/intermediate/` first, then `data/perturbation/`) and stops with a message if it is missing; with `CH3_PERTURB_STAGE2_ONLY=1`, script 11 and scripts 11b–11d regenerate every warming result from it. The construction of the intermediate from the cell-level files still needs `data/cells/`. Documented in `data/README.md`, `README.md` and the paper's availability statement. The README inside the Zenodo zip and the loose copy next to it were re-synced.
- **Paper.** Compiles without errors or warnings at 52 pages. A float page must now be at least three-quarters full (`\floatpagefraction` 0.75 in the preamble), which keeps the half-page tables of Sections 4.3–4.5 on the pages of their text instead of on pages of their own. The three figures of `01c_temp_comparison.R`, which the rerun re-saved with a new embedded date only, are kept at their committed versions.
- **From-scratch test (2026-11-18).** A clean copy of the repository files with all outputs deleted and the Zenodo archive unzipped (37 checksums OK) ran all 25 scripts without errors in 268 minutes with the cell files linked, and then stage 2 of script 11 and scripts 11b–11d again without them, from the archived intermediate (`CH3_PERTURB_STAGE2_ONLY=1`, 120 minutes). Of 128 regenerated outputs, 99 are byte-identical to the repository's (every CSV and RDS, including the bootstrap draws), `perturbation_validation.csv` differs only in its run timestamp, 10 tables only in the xtable date comment, and the 18 figures are pixel-identical at 150 dpi. The public route reproduces every output of the four perturbation scripts byte for byte, and the intermediate rebuilt from the cell files has the archive's checksum. The paper compiled from the regenerated outputs has identical text. Details in `README.md`, *Verification*.

### 2026-11-09 — Abstract rewritten (author's read-through)

- The abstract now leads with the contribution instead of listing results: the gap (reanalysis choice rarely examined), what the paper does (same demand model, three products, matched hours), the headline result (ERA5-Land best, 3–18% lower held-out error, 26 of 31 BAs significant, persists in 2019–2020), the mechanism check (coarsening), the economic magnitude (a tenth to a fifth of the warming response; 4 GW, about $0.4 billion a year) and the implication (report sensitivity to the reanalysis product). No parentheses or symbols; structured like the abstracts of Deschênes and Greenstone (2011) and Auffhammer, Baylis and Hausman (2017).
- The abstract is set in `\footnotesize` with 1.3 line spacing, so that it, the keywords and the JEL codes fit on the title page. Still 46 pages, no warnings.
- **Figure 4 (held-out RMSE by BA).** The three products' symbols were offset vertically within each BA row (`position_dodge`), which made them look misaligned. They now sit on the same line per BA, with a grey segment from the lowest to the highest RMSE showing the spread; `09_additional_figures.R` changed accordingly, its other figures are pixel-identical.
- **Figure 6 (spline robustness heatmap).** All 25 mean differences are positive and lie between 0.0146 and 0.0176, so on the diverging red-yellow-green scale centred at zero every cell was the same saturated green. The scale is now sequential over the observed range (light to dark green), which shows that the advantage is largest at the lowest degrees of freedom and shrinks mainly with the hour-of-year df; the caption no longer mentions red.
- **Terminology.** "Held-out" (machine-learning usage) is replaced by "out-of-sample", the term of the econometric forecasting literature, in the paper (47 places), the table captions written by `06_summary_tables.R`, `10b_coarsen_merra2_res.R` and `12_later_period.R`, the axis labels of `08b_extreme_temp.R` and `09_additional_figures.R`, and the README. The year that a fold predicts is called the left-out year. The methods bullet now defines the out-of-sample R² in words: the share of the left-out year's variance in log demand that the model predicts. One row label in `later_summary.csv` changes ("new left-out folds"); no number changes.

### 2026-11-06 — Out-of-period validation on 2019–2020 and a gigawatt illustration

Two additions before submission. No result of the 2016–2018 analysis changes.

- **Out-of-period validation (new script `12_later_period.R`, paper Sections 3.4 and 4.5, Table 7).** The Weather Model is evaluated on January 2019–June 2020, which the main analysis does not use, for all three products.
  - **ERA5-Land vs. NARR.** Extended cross-validation, new held-out folds 2019 and January–June 2020: ERA5-Land has the lower RMSE in 27 of 31 BAs; its RMSE is 10.0% / 3.3% / 18.2% below NARR's (East / West / ERCOT), against 9.8% / 3.4% / 17.7% in the main analysis; Diebold-Mariano tests favor ERA5-Land significantly in 21 BAs and NARR in none. Forecasts by the 2016–2018 models, errors as they are: 25 of 31 BAs; 5.1% / 1.3% / 19.2%; significant for ERA5-Land in 13 BAs and for NARR in 4 (PJM and three Western BAs); the models over-predict 2019–2020 demand, and these level errors make up a third to a half of the mean squared error in the East and West. The same forecasts with each BA's mean error within a year removed: 30 of 31 BAs; 11.2% / 2.8% / 19.4%; 22 significant, NARR none.
  - **ERA5-Land vs. MERRA2.** New folds: 31 of 31 BAs; 9.2% / 4.3% / 14.2%; 29 significant, MERRA2 none. Forecasts: 30 of 31 (31 level-adjusted); 26 (28) significant, MERRA2 significant in one Western BA before level adjustment.
  - **NARR vs. MERRA2.** NARR's narrow lead within 2016–2018 (24 of 31; 15 vs. 2 significant) does not persist: in the new folds NARR leads in 17 of 31 BAs, the regional RMSEs differ by +0.9% / −1.1% / +4.8% (NARR relative to MERRA2), and the tests split 8 vs. 5; forecasts 20 of 31 (19 level-adjusted). The paper now says that the two are effectively tied outside the estimation period.
  - Extending the window to December 2020 with the 2025 demand release changes little (ERA5-Land ahead of NARR in 28 of 31 and of MERRA2 in 31 of 31 in the new folds).
- **Inputs for 2019–2020 (`code/later_period/`, `data/later_period/`).** New scripts download the public sources and build BA-level demand, NARR, ERA5-Land and MERRA2 series with the regions, cells and population weights of the main analysis. Each first reproduces the analysis sample:
  - demand from `release_2019_Oct` equals the sample's in all 815,165 BA-hours;
  - NARR rebuilt from the raw 2015–2018 files equals the sample's time-corrected series in all 815,165 BA-hours to 2e-14, which confirms the one-hour correction independently of the archived series;
  - four rebuilt months of ERA5-Land match within the tolerance of script 11, and the weights built from the archived population grid and polygons equal those of script 11;
  - MERRA2 for twelve days of 2016–2018, retrieved through NASA's Earthdata Cloud OPeNDAP service like the later period, plus the surviving file of the original download, equals the sample's series exactly (9,475 BA-hours, to 2e-14).

  The raw 2018 and 2019 NARR files on disk, downloaded in January 2020, hold the same data as NOAA's current files. The four BA-level files are in the Zenodo archive (now 36 files with checksums, 181 MB zipped), so script 12 runs from the archive. Rebuilding the NARR and MERRA2 series needs the two weight files in `data/cells/`, which stay available on request for now.
- **Gates in script 12.** It stops unless its calendar and trend columns reproduce the sample's, the later NARR series lines up with ERA5-Land at lag 0, and its cross-validation code restricted to 2016–2018 reproduces `cv_results_all.csv`. All pass.
- **Gigawatt illustration (new script `11b_perturbation_gw.R`, paper Section 4.8).** Each BA's percentage response to warming is applied to its observed demand in the same hours. At +2°C, the Eastern BAs' peak-hour demand of 524 GW rises by 41.6 GW with ERA5-Land, 40.4 GW with MERRA2 and 37.6 GW with NARR. The 4.0 GW difference between ERA5-Land and NARR corresponds to about $0.4 billion per year at $100 per kW-year, close to PJM's 2025/2026 capacity price ($269.92 per MW-day). An earlier back-of-envelope figure of 4.5 GW used each product's own predicted baseline; the script uses observed demand for all products.
- **Paper.** Abstract, introduction, discussion, conclusion and the availability statement mention both additions, including that NARR and MERRA2 are effectively tied in 2019–2020. The caveat on the sample period and the future-work sentence are updated. Two references added (Auffhammer, Baylis and Hausman 2017; PJM 2025). Dollar amounts are set in math mode, because the text-mode dollar sign takes a bitmap font on this TeX installation. The paper compiles without warnings: 46 pages.
- **`00_setup.R`** defines `LATER_DIR`, `LATER_RAW_DIR`, `LATER_YEARS`, `LATER_PRODUCTS` and `LATER_FILES`, and its input check now covers the later-period files. **`run_all.sh`** runs script 12 in the core analysis and 11b after 11.
- **From-scratch test (2026-11-06).** A clean copy of the repository files with all outputs deleted and the Zenodo archive unzipped ran all 23 scripts without errors (00_setup, 12 and 11b again after the MERRA2 input was added). Of 103 regenerated outputs, 74 are byte-identical to the repository's, `perturbation_validation.csv` differs only in its run timestamp, 10 tables only in the xtable date comment, and the 18 figures are pixel-identical at 150 dpi; the paper compiled from them has identical text. Details in `README.md`, *Verification*.

### 2026-11-04 — Ninth-pass review: timing audit and claim scope

- **Held-out ranking (Section 4.2).** "The ranking ERA5-Land > NARR > MERRA2 is preserved in held-out evaluation" was too broad. In ERCOT's climate model, MERRA2's held-out R² exceeds NARR's by 0.00005 (0.914869 vs. 0.914822). The sentence now says:
  - ERA5-Land remains highest in each regional average;
  - NARR generally exceeds MERRA2;
  - the two are effectively tied in ERCOT's climate model.

  The Conclusion's ranking sentence now refers to ERA5-Land's lead and notes that NARR's lead over MERRA2 is narrow.
- **NARR timing audit.** `01_load_data.R` now writes `tables/narr_timing_audit.csv`, which records:
  - the anchor-phase errors: within 1.3e-9 °C from the 01, 04, …, 22 UTC hours and 0.7–1.0 °C from the other two phases;
  - the last archived hour;
  - the lag correlations with ERA5-Land before and after the shift, with the number of BAs peaking at each lag. NARR peaked at +1 h in 31 of 31 BAs before the shift and at 0 in 31 of 31 after it. MERRA2 peaks at 0 in 30 of 31; in West BA 4 the correlations are 0.874 at −1 h and 0.869 at 0;
  - West BA 1's UTC offsets before and after the El Paso correction.

  `all_data.RDS` is unchanged byte for byte.
- **Raw-file cross-check.** The new script `code/audit/narr_timing_rawcheck.R` is run by hand, because it needs a raw NOAA file and the request-only cell file. It sampled 25 cells at random. For every one, the archived values stamped 01, 04, 07 and 10 UTC on 2016-01-01 equal a grid cell's analyses at 00, 03, 06 and 09 UTC in the raw `air.2m.2016.nc` exactly. None matches at the analysis times themselves. The results are in `tables/narr_timing_rawcheck.csv`.
- **Paper, data section.** It now states that the archived NARR series was found to be one hour late and was corrected, with the lag evidence. Section 3.3 states that El Paso Electric's calendar variables are recomputed in Mountain time.
- **Availability wording.** Until the repository and the Zenodo archive are public, `README.md` and the paper's last availability sentence use future or conditional wording.
- **Perturbation gate.** Script 11's gate now also requires unique (BA, hour) keys in the aligned data and in the reconstruction (new `keys_unique` column). With unique keys, the coverage check means every aligned BA-hour is matched exactly once. The key sets need not be equal: the reconstruction covers every hour of 2016–2018, including 715 BA-hours outside the aligned sample, which are not used. Stage 2 was rerun: all nine gates pass, and every output is unchanged except `perturbation_validation.csv`.
- **References.** BibTeX now keeps the capitals in "Pakistan" and "North American Regional Reanalysis".
- The paper compiles without warnings: 41 pages, all fonts embedded.

### 2026-11-03 — From-scratch replication test after the code review

- **Setup.** Commit `8d27633`, the head of `main` on GitHub, was cloned into an empty folder, and all outputs and `paper.pdf` were deleted. The Zenodo archive was unzipped into `data/` (all 32 SHA-256 checksums match), and the ERA5-Land and cell-level folders were linked in.
- **Run.** With no `CH3_*` variables set, all 21 scripts ran without errors in 147 minutes, and the paper compiled without errors or warnings (41 pages, all fonts embedded).
- **Comparison with the committed outputs** (90 files; none missing, none extra):
  - 61 are byte-identical, including every CSV and RDS file except `perturbation_validation.csv`, which differs only in its run timestamp;
  - 10 tables differ only in the xtable date comment;
  - the 18 PDF figures have identical text and pixel-identical rendering at 150 dpi, and differ only in the embedded creation date;
  - the compiled paper's text is identical except the date on the title page.
- **Peak memory** was measured for every script; the README's timing table now covers all runs.

### 2026-11-02 — Code review fixes

A review of all 22 analysis scripts, with every significant finding verified, found two data errors in the archived inputs, a significance test that understated uncertainty, and a set of presentation and documentation problems. All are fixed. The full pipeline was rerun (`bash run_all.sh all`, 147 minutes, no errors) and every number in the paper updated.

- **NARR time stamps (data error).** The archived NARR series, both the BA files and `cells/narr_temp_by_cell.RDS`, are stored one hour late. Three checks show this:
  - re-interpolating from the 01, 04, …, 22 UTC hours reproduces the series to 1e-9 °C in all 31 BAs, while NARR's analyses are at 00, 03, …, 21;
  - the series ends at 22:00 UTC on 2018-12-31, one hour after the last analysis in the raw file;
  - its hourly changes line up with ERA5-Land's at a one-hour lag (MERRA2's at none).

  A one-hour-old temperature fits demand better, so the error flattered NARR. `01_load_data.R` and script 11 now move NARR one hour earlier. `01_load_data.R` also stops unless every product's hour-to-hour temperature changes line up with ERA5-Land's at lag 0.
- **El Paso Electric (West BA 1)** had its local-time columns in Central time, the zone of its polygon centroid. They are now recomputed in Mountain time by `set_local_time()` in `functions.R`, in 01 and in 10, 10b and 10c.
- **Diebold-Mariano tests.** The hourly loss differential is strongly autocorrelated: for ERA5-Land vs. NARR, the median autocorrelation is 0.89 at one hour, 0.39 at one day and 0.11 at one week. The 29-hour Newey-West window therefore understated uncertainty.
  - The main test now averages the loss differential within calendar weeks and uses a Newey-West variance of the weekly means (bandwidth 4 weeks).
  - 04b reports the hourly 29-hour, 1-week, 2-week and 30-day variants and daily means, and writes `dm_loss_autocorrelation.csv`.
- **Results after the fixes** (old values in brackets):
  - **Held-out fit:** ERA5-Land best in 28 of 31 BAs [25]; RMSE 9.8% / 3.4% / 17.7% below NARR's [5.7 / 2.0 / 13.6]; East illustration about 150 MWh per BA-hour [85].
  - **In-sample fit:** ERA5-Land highest in all 15 Western BAs [NARR led in 5]; East NARR average 0.909 [0.917, which was also a rounding error for 0.916].
  - **DM tests (weekly):** ERA5-Land significantly better than NARR in 26 of 31 BAs (15 East, 10 West, ERCOT) and NARR in none [23 and 2 with the 29-hour window]; Benjamini-Hochberg keeps 25 of 26.
  - **Temperature comparison:** ERA5-Land–NARR correlations 0.989 / 0.988 / 0.986 [0.984]; mean absolute differences 1.1 / 1.3 / 1.3 °C [1.3 / 1.5]. ERCOT is now included.
  - **Warming responses:** +1°C summer spreads 0.50 / 0.37 / 0.63 points [0.38 / 0.43 / 0.51]; +2°C spreads 1.04 / 0.76 / 1.29. The orderings are unchanged: ERA5-Land largest in the East and ERCOT, NARR in the West. ERA5-Land's CDH coefficient now exceeds NARR's in all 15 Eastern BAs [14]. Paired ERA5-Land − NARR differences: +0.50 East, −0.09 West [+0.38, −0.15].
  - **NARR vs MERRA2:** NARR's lead is narrow. MERRA2 matches or exceeds NARR in ERCOT's climate model and has lower average held-out RMSE in the Eastern spring and the ERCOT summer; the Discussion says so.
  - **Optimal splines:** same sign as the fixed specification in 15/15 East and 14/15 West; marginal weather contribution for NARR 65.1% East and 45.5% West [68.1, 47.9].
  - **Spline grid:** now all 15 Eastern BAs × 25 combinations; ERA5-Land is ahead in all 375 [the earlier single-BA grid, of the smallest BA, had 5 negatives].
  - **Extreme temperatures:** East cold −0.011, mild and hot −0.007, West hot −0.005. A new robustness sentence defines the regimes by other products' temperatures and by the three-product mean (`extreme_temp_reference_sensitivity.csv`).
  - **Coarsening:** the ERA5-Land arms are unchanged; against NARR the 0.3° arm wins 11 of 15 Western BAs [10], native 12 [9]. The gaps are restated against NARR (0.3°) and MERRA2 (0.5°).
- **Text corrections:**
  - the population weighting is described accurately: counts summed over 32 × 32 blocks (about 0.27°) and interpolated bilinearly onto each grid;
  - the coarsening conclusion is qualified, since all arms share that population surface;
  - Figure 1's caption now says pooled BA-hours;
  - season definitions are added, and Table 8's caption gives the summer and winter months;
  - the tuning of the optimal splines on NARR-based data is disclosed;
  - the reconstruction-error bound now says CDH and HDH pooled;
  - peak-hour spreads are stated instead of "similar".
- **Figures and tables:**
  - fonts are embedded (the default `pdf()` device left Helvetica and Symbol unembedded), via `save_fig()` with `cairo_pdf`;
  - Figure 9 uses the standard dataset colours;
  - Figure 5's bars are sorted within each panel, with the ERCOT statistic in the subtitle;
  - Figure 11 has one legend;
  - the correlation heatmap says "ERA5-Land", and the seasonal heatmap keeps signs on values that round to zero;
  - the Taylor diagram gains an ERCOT panel and labelled correlation rays;
  - Table 9 lists every constituent's region;
  - the coarsening table prints minus signs.
- **Code safety:**
  - 01b checks that the three products' rows line up;
  - script 11's gate checks every BA, with tolerances of 1e-9 for NARR and MERRA2, and deletes a stale validation file at start-up;
  - the Table 6 code stops on missing results instead of printing hard-coded ERCOT counts, and counts wins explicitly;
  - script 03 prints the held-out numbers quoted in the paper;
  - an always-true check (08) and dead code (07) are removed;
  - the coarsening Python script skips only up-to-date outputs.
- **Paper:** 41 pages. The abstract was trimmed so the JEL codes stay on page 1.

### 2026-11-02 — Eighth-pass review

The review found no numerical mismatch; its three requested changes and one polish item are done:
1. **Release and availability:**
   - **Repository:** created at <https://github.com/Sisihawaii/reanalysis-temperature-demand>, private until submission. The first commit holds the state before this pass.
   - **Paper:** the availability statement gives the real repository URL and says the code "will be made public" and the BA inputs "will be archived" on Zenodo (DOI to be added once the record is reserved). This replaces the literal `USERNAME/REPOSITORY` and `zenodo.XXXXXXX` placeholders.
   - **Cell files:** the cell-level NARR/MERRA2 files stay private by decision, and the paper and READMEs now say so plainly: available on request; without them, script 11 cannot be rerun. The README no longer calls them "too large for the archive" (Zenodo allows 50 GB per record).
   - **MERRA-2 source:** the surviving file for 2016-01-01 identifies the collection as `M2I1NXASM` (`inst1_2d_asm_Nx`, hourly instantaneous), version 5.12.4, DOI 10.5067/3Z173KIE2TPD. Its metadata records the exact OPeNDAP request, now quoted in `data/README.md`; the paper names the collection.
2. **Retransformation:** a constant factor cancels from each BA's response but not necessarily from the regional totals, which add exponentiated predictions across BAs.
   - Script 11 now saves each model's Duan smearing factor (`smear` in `perturbation_sensitivity.csv`; 1.0006–1.0052) and writes `perturbation_smearing_check.csv`.
   - Weighting the BAs by these factors changes the regional totals by at most 0.0006 percentage points, and the reported summer totals by less than 0.0004 (0.00018 at +1°C, as the review found). The paper and README state this; Duan (1983) is added to the references.
3. **Table 14:** the caption notes that rounded parts may differ from the total by 0.01.
- **Polish:** links are dark blue text instead of colored boxes (`hyperref` `colorlinks`). The longer availability text adds a page (40 pages).
- **Verification:** stage 2 of script 11 was rerun from the saved intermediate. All gates pass, and every other output is byte-identical, apart from the run timestamp in `perturbation_validation.csv` and the figure's creation date. The paper compiles without errors or warnings.
- **Not done (optional new research suggested by the review):** an out-of-period test on post-2018 data, and calendar-block bootstrap intervals for the paired contrasts.

### 2026-10-30 — Presentation fixes

- **Product name:** the paper (97 places), the labels and comments of the analysis scripts, and the README now use the official name "ERA5-Land". The text had said "ERA5-land", while the perturbation tables and Figure 9 already said "ERA5-Land". The archived preprocessing scripts are unchanged. Because "L" is slightly wider than "l", the abstract grew by one line and pushed the JEL codes onto page 2; dropping one "the" from its last sentence brings them back to page 1.
- **Table 2** (`table_temp_summary.tex`, script 01c):
  - Temperatures print with the one decimal they are rounded to ("16.4", not "16.40"; "10.0", not "10.00"), and degree-hours with two.
  - Headers are "Region" and "Dataset", and regions are "East" and "West".
  - The caption states the units and that each entry averages BA-level statistics.
- **Appendix Table 13** (`table4_seasonal_rmse.tex`, script 06) had the same lowercase headers and region names. It now matches the other tables: regions in the order East, West, ERCOT, and products in the order ERA5-Land, NARR, MERRA2.
- **Figures 2 and 3** (script 07): the bars of the left-hand R² difference panel were grey, so ERA5-Land and MERRA2 could not be told apart. `c("ERA5-land" = COLORS["ERA5-land"], …)` named the colors "ERA5-land.ERA5-land", so the fill scale never matched. The bars now use the dataset colors and have a legend.
- **Appendix layout:** Appendix B starts on a new page after Appendix A's two maps. Its heading had sat alone at the bottom of a page, and Appendix A's second map was printed after it. The appendix figures use `[!htbp]`, so consecutive figures can share a page. The paper is 39 pages instead of 40.
- **Regeneration:** scripts 01c, 02, 03, 05, 08b, 06, 07, 07b, 09 and 10b were rerun. A file-by-file comparison with the previous outputs, with the label replaced, finds every other output identical. The only differences are the two tables above, Figures 2 and 3, and the legend order of `fig6_resolution_vs_r2.pdf`, which is not used in the paper. The paper compiles without errors or warnings.

### 2026-10-29 — Seventh-pass review

**ERA5-Land population weights rescaled to sum to one** (found while checking review item 2). ERA5-Land has no values over water. The original ERA5-Land preprocessing, and scripts 10, 10b, 10c and 11, dropped those grid cells but did not rescale the remaining population weights, so every archived ERA5-Land BA series (`temp`, `cdh_18`, `hdh_18`, `climH`, `climC`) was m times the population-weighted mean over the cells with data. m is constant within a BA and ranges from 0.952 to 1 (below 1 in 15 of 31 BAs; mean 0.984 East, 0.996 West, 0.997 ERCOT). NARR and MERRA2 cover every cell (m = 1).
- `01_load_data.R` recovers m exactly from the identity `cdh_18 - hdh_18 = temp - 18 m` (constant to 1e-16 within each BA) and divides it out; m per BA is written to `era5land_weight_mass.csv`. The Zenodo inputs are unchanged. Scripts 10, 10b, 10c and 11 divide by the sum of the weights over the cells with data.
- Unchanged, because the weather terms enter the models linearly: every demand-model result (in-sample and held-out R², RMSE, Diebold-Mariano tests, seasonal and robustness results, coarsening experiment).
- Changed: ERA5-Land temperature levels. The East ERA5-land − NARR mean difference goes from −0.67 to −0.38°C and the mean absolute difference from 1.46 to 1.31°C (West −0.20 → −0.14 and 1.48 → 1.49); Table 2's ERA5-land rows rise by 0.1–0.2°C, and the Taylor diagram's SD ratios change. The extreme-temperature regimes change where the 30°C threshold applies to ERA5-Land temperature: Eastern hot hours range 140–1,601 (was 33–1,414), and the East hot RMSE difference at the 200-hour minimum is −0.005 (was −0.006); all other quoted values are unchanged. Cold-regime and quantile results are unchanged, since the rescaling keeps signs and ranks.
- Perturbation: script 11's gate now compares rescaled with rescaled degree hours and agrees more closely (ERA5-Land mean |error| 0.00045 / 0.00066 / 0.00022, max 0.015 / 0.021 / 0.002 for East / West / ERCOT; previously 0.0013 / 0.0007 / 0.0002 and 0.030 / 0.021 / 0.002). Table 8 changes in one cell (+2°C East ERA5-Land summer, 8.64 → 8.65) and the stability table in one bound (0.24 → 0.25).

**Review items:**
1. Methods: the BA-specific spline degrees of freedom of Roberts et al. (2022) were selected by three-fold leave-one-year-out cross-validation on held-out log-demand RMSE (archived `code/preprocessing/5_optimal_splines/`), not by BIC.
2. Comparable units: with the rescaled weights, ΔCDH − ΔHDH = 1 at +1°C for every product. ERA5-Land's CDH coefficient exceeds NARR's in 14 of 15 Eastern BAs (was "all 15"; Eastern BA 6 flips) and in ERCOT; NARR's exceeds ERA5-Land's in 13 of 15 Western BAs. The East summer ΔCDH range is 0.93–0.95 (was 0.93–0.94). New BA-level diagnostic `perturbation_decomposition.csv` with the retained masses (`m_archived`, `m_recon`) and the fitted coefficients.
3. HDH term: each response is split into CDH and HDH parts by perturbing one term at a time, with the small interaction split equally (new appendix Table 14; `perturbation_decomposition_summary.csv`, `table_perturbation_decomposition.tex`). The HDH part lowers the summer response by about 0.2 pp in the West (a tenth of the CDH part), 0.04–0.06 pp in the East and almost nothing in ERCOT, and differs across products by at most 0.02 pp. The cross-product contrasts therefore come almost entirely from the CDH term, mainly from the coefficients (increments differ by about 2% / 5% / 0.1%, mean coefficients by up to 8% / 20% / 15%). Results and Discussion rewritten accordingly.
4. Availability: the paper states the practical limits (preprocessing archived as run with the original machine paths; the original ERA5-Land daily and MERRA2 download scripts were not preserved). SHA-256 checksums of the four cell-level files are in `data/README.md`, also inside the Zenodo zip. The GitHub/Zenodo placeholders and the decision on the cell files remain on the personal checklist, which now recommends a second Zenodo record.
5. The across-BA standard errors are described as descriptive in the text and in the appendix table (title "Cross-BA variation and year-refit stability", column "descriptive SE").

**Polish:** abstract shortened from about 245 to 160 words so that it, the keywords and the JEL codes fit on page 1; reconstruction tolerance stated as upper bounds (mean below 0.0007, maximum below 0.021); float-only pages top-aligned, which removes the large gap above the last appendix table. The optional out-of-period test was not run (it needs post-2018 weather for all three products).

**Clean-room test:** the files git would track were copied into an empty folder and all outputs and `paper.pdf` were deleted. The Zenodo archive was unzipped into `data/` (all 32 checksums match), and scripts 00b–11 ran with no `CH3_*` variable set. Every script ran without errors, and the paper compiles without errors or warnings: 40 pages, with the abstract, keywords and JEL codes on page 1. Against the outputs from before the rescaling:
- 62 files are identical or equal up to floating-point rounding (largest relative difference 3e-11). These include every model-fit, Diebold-Mariano, seasonal, robustness and coarsening result.
- 21 changed as intended (temperature levels, extreme-temperature regimes, perturbation).
- 4 are new.

The regenerated outputs replace those in `output/`, and the numbers the paper quotes from the changed files were checked against them. README *Verification* and the run-time table were updated: the run times now span both clean-room tests, and this run was roughly twice as slow in 02b and 10c because of background load.

**Backup:** `output/legacy/snapshot_2026-10-29_before_seventh_pass.tar.gz` (ignored) holds the tracked files as they were before this pass.

### 2026-10-29 — Author email

Corrected the author email on the title page of `paper.tex` to sisiz@hawaii.edu.

### 2026-10-28 — Sixth-pass re-check and clean-room replication test

**Sixth Codex review re-checked against the current code and paper:** all acceptance checks hold. All 9 validation gates pass, each product has 31 correctly identified BAs with full hour coverage, and the sensitivity file has 186 rows with 15 Western ERA5-Land BAs per shift. Table 8, Figure 9 and the text agree with the CSVs, and the paired and year-refit numbers are visible. Figure 9 is ordered within each region, no resolution-causal claim remains, and regional totals use each window's own predicted baseline.

**Paper:**
- Results: the +1°C regional summer responses and spreads are now quoted to two decimals, as in Table 8. The West NARR value had been rounded from the table's 2.05 to 2.1 (true value 2.048), which made the quoted values imply a 0.5 pp West spread instead of 0.43
- Figure 9 caption states that BAs are ordered by the cross-product spread of their summer response
- Code and data availability: mentions the master script, and no longer says the Zenodo inputs regenerate every table and figure (the coarsening and perturbation results also need the ERA5-Land and cell-level files)

**Replication package:**
- New `run_all.sh`: core mode runs scripts 00b–09, `all` adds 10c, 10, 10b and 11; console logs go to `logs/` (ignored)
- README: running order rewritten as a table of each script's true dependencies (02b, 03, 07b and 08 read script 02's output, 09 reads 01c's, and 07b was missing), with measured run times and peak memory; new Verification section; script 11 stage times and gate wording updated; package list without the unused `viridis` and the base package `splines`
- `data/README.md` and `code/preprocessing/README.md`: corrected the "every main table and figure" wording and the misattributed ERA5-Land degree-hour check (it is script 11's validation gate; 10c compares model fit, with a maximum held-out R² difference of 0.0001)
- Outputs: `extreme_temp_threshold_sensitivity.csv` replaced by the regenerated file (same values, row order of the current code); `fig5_seasonal_heatmap.pdf` restored, since script 07 builds it from the current held-out seasonal results; `coef_comparison.csv` and `table4_seasonal_r2.tex`, which no current script writes, moved to `output/legacy/` (ignored)
- `00_setup.R` package comment lists the packages actually used

**Clean-room test:** the files tracked by git were copied into an empty folder with every output deleted, the Zenodo zip was unzipped into `data/` (32/32 checksums matched), and the ERA5-Land and cell-level files were linked in. Scripts 00b–11 ran without errors and without any `CH3_*` variable set, and the paper compiled from the regenerated outputs. 53 outputs were byte-identical, and the remaining 29 differed only in embedded dates, xtable comments, the validation run-time column, or row order. `bash run_all.sh` with only the Zenodo archive reproduced the same core outputs.

**Personal checklist:** `SUBMISSION_TODO.md` (ignored) lists the remaining steps before submission.

### 2026-10-27 — Replication package (GitHub + Zenodo)

**Data layout and paths:**
- New `data/` folder with a documented layout (`data/README.md`): `ba_inputs/`, `shapefiles/`, `population/`, `era5land/`, `cells/`; only the README is tracked by git. A Zenodo archive of `ba_inputs/` + `shapefiles/` + `population/` (38 files, 235 MB, with a sha256 manifest) was built in `../Chapter3_Publication_zenodo/`
- `00_setup.R` defines every input path (`DATA_DIR` → `data/`; `BA_INPUT_DIR`, `SHAPE_FILES`, `POP_FILE`, `ERA5LAND_DIR`, `COARSEN3X_DIR`, `COARSEN5X_DIR`, `CELL_FILES`), overridable with `CH3_DATA_DIR`, `CH3_ERA5LAND_DIR`, `CH3_COARSEN3X_DIR`, `CH3_COARSEN5X_DIR`, `CH3_CELL_DIR`; removed the unused `shp_15` / `r2_all` entries and the `CH3_ELEC_DIR` variable
- Removed the last hardcoded machine paths (`00b_ba_mapping.R`, `07b_ba_map.R`); scripts 10, 10b, 10c and 11 use the central paths. `07b` reads the lon/lat polygons (same geometry as the LCC originals; `ID` cast to integer) and projects them to the original Lambert Conformal Conic definition for display, so the maps are unchanged
- Script bootstrap: every script now locates `code/` whether `source()`d or run with `Rscript` from any working directory (the previous `sys.frame(1)` one-liner failed under `Rscript` with "not that many frames on the stack"); `00_setup.R` finds the project root the same way

**Preprocessing archive (`code/preprocessing/`):** 17 upstream R scripts (downloads and shapefiles, cleaned EIA-930 demand aggregation, weather-to-BA population weighting for NARR / ERA5-Land / MERRA2, demand-weather combination, optimal-spline training) archived unchanged, plus the two ERA5-Land Python scripts (data directory now taken from `CH3_ERA5LAND_DIR`); `code/preprocessing/README.md` documents the chain and its known gaps

**Repository hygiene:** `.gitignore` (data/, `all_data*.RDS`, `DW*_era5_*.RDS`, `output/intermediate/`, staging dir, LaTeX build files, `.DS_Store`, `IMPROVEMENT_PLAN.md`); README rewritten around the replication package (what is where, environment variables, input format, provenance)

**Paper:** the Data section and the new "Code and data availability" section state that the demand series is the screened and imputed EIA-930 release v1.1 of Ruggles et al. (2020, *Scientific Data*; new reference `ruggles20`) and point to the GitHub repository and the Zenodo archive (URL / DOI placeholders to fill in)

### 2026-10-26 — Fifth and Sixth Codex Review Responses (perturbation analysis)

**`code/11_perturbation_analysis.R` rebuilt:**
- ERA5-Land population weights are rebuilt on the monthly NetCDF template (aggregate ×32 → bilinear project → exact extract, as in 10c); the archived ERA5-Land popweight file indexed a different raster layout and mislocated cells
- BAs merged by verified ID (ERCOT shapefile ID 5723 → `sf_id` 1), no positional mapping; hard validation gate (31 BAs, full hour coverage, mean |err| ≤ 0.01 and max ≤ 0.10 degree-hours) that stops before any publication output is written; `perturbation_validation.csv` always written
- Two-stage design with the intermediate in `output/intermediate/`; `CH3_PERTURB_STAGE2_ONLY=1` reruns stage 2; stale outputs deleted at start-up and a staging directory promoted only after the gate passes
- Deltas applied to the aligned BA data; matched-hour denominators; local-month seasons; common peak hours (top 1% of observed demand per BA); regional totals from each window's own baseline predicted demand; leave-one-year-out refits and paired cross-product differences with standard errors (`perturbation_paired.csv`, `perturbation_stability.csv`, appendix `table_perturbation_stability.tex`)
- Figure 9 per-region ordering fixed (region-specific factor key); `:=` on a `readRDS` object inside a function fixed with `setalloccol()`

**Paper:** abstract, methods, results, discussion and conclusion rewritten around the regenerated numbers (+1°C summer spreads of 0.4 / 0.4 / 0.5 pp in East / West / ERCOT; ERA5-Land largest in the East and ERCOT, NARR in the West; stable across refits); no resolution-causal claim; NARR described as cubic-spline (not linearly) interpolated; appendix renamed "Additional Figures and Tables" and the stability table added; Figure 9 caption shortened; 38 pages, zero overfull boxes

**README:** script 11 section rewritten (method, required inputs, two stages, validation-gate values from the 2026-10-26 run, stale-output protection)

### 2026-10-23 — Fourth Codex Review Response

**Factual corrections (A items):**
- Removed false NARR-discontinuation claim (NARR is updated through Sept 2026). Replaced with dataset-agnostic recommendation
- Fixed Bloomfield et al. reference: corrected from *Advances in Applied Energy* (wrong DOI) to *BAMS* workshop report (DOI 10.1175/BAMS-D-20-0256.1) with correct author list
- Fixed Staffell-Pfenninger title: removed "in Europe" (study is about Britain)
- Fixed Mistry paraphrase: changed "ERA5" to "ERA5-Land" (correct product in that study)
- Fixed literature sentence: S&P is an "original modeling study" not a "review"; Bloomfield is a "workshop report"
- Corrected MWh interpretation: 0.0038 log points → ~85 MWh (was 0.004 → 89 MWh); reframed as "illustrative error scale" with caveat that log-RMSE difference is not directly an MWh forecast error reduction
- Fixed dot-whisker plot caption: now says "Eastern and Western Interconnects (30 BAs)" (ERCOT excluded in code)
- Qualified assimilation explanation: ERA5-Land does not directly assimilate observations, inherits via ERA5 atmospheric forcing; cannot attribute ranking to any single design factor
- Recast climate-projection paragraph as conditional ("potential implications", "could propagate") rather than asserting tested result; removed S&P citation from that claim; scoped to motivation

**Reproducibility (C items):**
- Regenerated `dm_bandwidth_sensitivity_detail.csv` (was missing; 90 rows, 30 BAs × 3 bandwidths)
- Added Benjamini-Hochberg correction to DM section: all 25 nominally significant directional results retained at 5% FDR
- Added BH computation to `code/04_diebold_mariano.R`, outputs `dm_bh_correction.csv`
- Fixed seasonal heatmap: excluded ERCOT (was showing "NA" facet label); updated caption
- Updated Taylor diagram caption: ERA5-Land is "a plotting reference, not observed truth"
- Included `table4_seasonal_rmse.tex` in appendix (three-way seasonal RMSE table)
- Fixed marginal weather contribution description: "adjusted-R² gap ratio" with displayed formula (was "share of unexplained variance")
- Added `09_additional_figures.R` to README run-order
- Noted bandwidth sensitivity covers East/West only
- Fixed CODE_DIR bootstrap in `04b_dm_bandwidth_sensitivity.R`
- Paper compiles cleanly at 33 pages, zero overfull hbox warnings


### 2026-10-21 — Visualizations, Applications, and Literature Expansion

**New figures (4 added):**
- `fig_dotwhisker_rmse.pdf`: Cleveland dot plot showing held-out RMSE for all 31 BAs by dataset (main text)
- `fig_seasonal_heatmap.pdf`: Heatmap of ERA5-NARR RMSE difference by BA × season with diverging colors (main text)
- `fig_spline_robustness.pdf`: Heatmap of ERA5-NARR R² difference across 25 spline df combinations (main text)
- `fig_taylor_diagram.pdf`: Taylor diagram comparing NARR and MERRA2 temperature against ERA5-land reference (appendix)
- Embedded 3 previously unused figures in appendix: `fig4_r2_climate_model.pdf`, `fig_temp_correlation.pdf`
- Created `code/09_additional_figures.R` for all new figures

**Application / "so what" improvements (paper.tex):**
- Added climate-projection paragraph: reanalysis-trained demand models feed into climate-impact projections, so dataset choice matters beyond the 2016–2018 window (cites Auffhammer & Aroonruengsawat 2011, Staffell & Pfenninger 2018)
- Added NARR discontinuation note: NARR production ended 2023, ERA5-land is the only viable option going forward
- Added ERA5-land assimilation advantage: IFS Cy41r2 assimilates more observational data than NARR/MERRA2 systems
- Translated RMSE to practical units: 0.004 log-point RMSE difference ≈ 89 MWh/BA/hour (0.4% of demand)
- Added practical recommendations paragraph at end of Discussion

**New references (3 added to references.bib):**
- Auffhammer & Aroonruengsawat (2011, *Climatic Change*) — climate-impact demand projections
- Staffell & Pfenninger (2018, *Energy*) — weather impact on electricity supply/demand in Europe
- Bloomfield et al. (2021, *Advances in Applied Energy*) — review of reanalysis in energy systems

**Literature framing (paper.tex Introduction):**
- Strengthened contribution paragraph: connected to Auffhammer et al. (2013) "not innocuous" point, cited recent energy-weather reviews

**Structural improvements:**
- Replaced hardcoded CV and DM summary tables with `\input{}` of generated .tex files (code-prose consistency)
- Added dataset characteristics table (Table 1) in Data section
- Moved climate model R² tables to appendix
- Added `code/06_summary_tables.R` generation of `table_cv_summary.tex` and `table_dm_summary_main.tex`
- Fixed dataset table overfull hbox by using `\small` font and abbreviated columns
- Paper compiles cleanly at 32 pages with zero warnings

### 2026-10-22 — Third Codex Review Response

**Citation and literature fixes:**
- Removed invalid Dang-Ngo et al. (2015) IAUC Newsletter reference (article not found in issue 56). Replaced with `\citep{msm22}` for the same point about station placement
- Fixed Tulger Kara compound surname in BibTeX (`{Tulger Kara}, G.` not `Kara, G. T.`)
- Fixed Mistry et al. author list: reduced from 65 individual consortium members to first 3 + "and others" with MCC network note, matching publisher byline style
- Nuanced Sheridan et al. paraphrase: now notes geographically varying agreement and that coarser ERA5 can match stations as well as finer ERA5-Land for extreme event identification
- Added Hong, Wang, and White (2015, *Int. J. Forecasting*) — weather station selection for load forecasting
- Added Ramirez Camargo and Schmidt (2020, *Sustainable Energy Technologies and Assessments*) — ERA5-Land vs MERRA-2 for PV simulation
- Sharpened contribution statement: now explicitly acknowledges prior outcome-based weather comparisons exist

**Interpretation fixes:**
- Removed temporal resolution attribution for NARR vs MERRA2 (products differ in many dimensions)
- Fixed "share of unexplained variance" to explicit formula: $(R^2_w - R^2_b) / (1 - R^2_b)$ using adjusted R²
- Added cold-regime BA denominators (12/15 East, 14/15 West) beside extreme temp results
- Labeled RMSE as "log-demand RMSE" and effect sizes as "averaged across BAs"
- Softened in-sample vs held-out R² gap interpretation (different metrics, not a clean generalization test)
- Scoped conclusion recommendation to "similar retrospective load-modeling applications"

**Reproducibility:**
- Created `code/04b_dm_bandwidth_sensitivity.R` with parameterized bandwidth, saving BA-level test stats and p-values
- Fixed CODE_DIR bootstrap: all 14 scripts now self-locate their directory before sourcing 00_setup.R
- Fixed `\cite` → `\citep` for parenthetical citations (line 54)

**PDF presentation:**
- Shortened abstract (~40% shorter) to fit on page 1
- Added `microtype` package — eliminated all overfull hbox warnings
- Updated README.md title ("Forecast" → "Modeling"), seasonal description (held-out RMSE, not R²/coefficients)
- Removed stale `fig5_seasonal_heatmap.pdf` (from old in-sample seasonal run)
- Fixed seasonal table precision in 06_summary_tables.R (`digits=4`), renamed label/file to `seasonal_rmse`

### 2026-10-21 — Bibliography, Citations, and Replication (Second Codex Review, cont.)

**Bibliography overhaul:**
- Created `references.bib` — managed BibTeX file replacing hand-written `\begin{thebibliography}`
- All 17 references now in .bib with DOIs where available
- Replaced Molod et al. (2015) GEOS-5 paper with Gelaro et al. (2017) — the canonical MERRA-2 product description (Journal of Climate, 30(14):5419–5454)
- Mistry et al. (2022) now includes full 65-author list (was truncated to 3)
- Converted all manual "Author et al.\ (Year)" citations to natbib `\citet{}` commands

**Replication improvements:**
- `code/00_setup.R`: Replaced hardcoded absolute paths with configurable paths. Project root auto-detected from script location or `CH3_ROOT` env var. Data directory configurable via `CH3_DATA_DIR` env var (falls back to author's local path)

### 2026-10-21 — Second Codex Review Response

**Code fixes:**
- `functions.R`: Rewrote `seasonal_r2()` to use leave-one-year-out held-out predictions instead of in-sample fitted values. Removed misleading `adj_r2` column; returns only `rmse` and `n_obs` per season
- `05_seasonal_analysis.R`: Rewrote to call updated held-out `seasonal_r2()`. Removed in-sample CDH/HDH coefficient comparison
- `06_summary_tables.R`: DM summary table now reports directional significance (Ds1_signif, Ds2_signif) instead of lumping all significant results. Seasonal table uses RMSE (not adj_r2)
- Re-ran 05_seasonal_analysis.R and 06_summary_tables.R with fixes

**DM bandwidth sensitivity analysis (new):**
- Computed DM tests at bandwidths 29, 72, and 168 hours for East and West ERA5 vs NARR
- East: 14/14/13 significant ERA5 wins — highly stable
- West: 8/8/8 significant ERA5 wins, 2/2/2 NARR wins — fully stable
- Saved results to `dm_bandwidth_sensitivity.csv`

**Paper.tex corrections (responding to second review Sections 1–5):**
- Section 1: Updated seasonal numbers from held-out analysis — East: Summer 14/15 (was 13), Winter 11/15; West: Fall only 7/15 (was 8). Changed seasonal interpretation to note Western fall is not a clear ERA5 win
- Section 2: Fixed Roberts et al. citation (iScience 25(9), 104940; correct authors: Roberts, Zhang, Yuan, Jones, Fripp). Fixed Kara and Elbir (2024) citation (correct journal: Dokuz Eylül Üniversitesi). Fixed Xu et al. (2022) citation (correct journal: J. Hydrology: Regional Studies). Added ERA5-Land citation (Muñoz-Sabater et al., 2021)
- Section 3: Added HAC bandwidth sensitivity paragraph reporting stability across bw=29/72/168. West ERA5 wins stable at 8 across all bandwidths. Fixed DM summary table column headers for directional clarity
- Section 4: Added practical effect sizes (East 5.7%, West 2.0%, ERCOT 13.6% RMSE reduction). Tempered "holds across all seasons" claim — now notes Western fall exception (7/15). Changed "forecasting is most challenging" to "modeling" for consistency with retrospective framing. Added BA-level distribution caveat for Western results
- Section 5: Filled email placeholder (address corrected 2026-10-29). Removed abstract `\clearpage` to fix page break. Added `\clearpage` before appendix figures to fix float ordering (tables were appearing after maps)

### 2026-10-19 — Major Revision (Codex Review Response)

**Code fixes:**
- `functions.R`: Fixed OOS R² from squared correlation (cor²) to proper predictive R² (1 - SSres/SStot). Previous metric inflated held-out scores and could change rankings.
- `08b_extreme_temp.R`: Rewrote to use ERA5 temperature as common reference for defining temperature regimes across ALL datasets (previously each dataset used its own temperature, creating different sample sizes — ERA5 had 10,709 hot hours vs NARR's 26,716 in East). Now uses held-out (leave-one-year-out) predictions instead of fitted residuals.
- `04_diebold_mariano.R`: Fixed misleading code comment ("positive = ERA5 better" → correctly "negative loss_diff = ERA5 better")
- `06_summary_tables.R`: Fixed East table caption from "East Interconnect and ERCOT" to "Eastern Interconnect" (table didn't include ERCOT)
- Re-ran 03_cross_validation.R and 08b_extreme_temp.R with fixes

**Paper.tex corrections (responding to reviewer items A1–D):**
- A1: Reframed spline specification — fixed df=5 is now explicitly the primary spec; BA-specific optimal splines are the sensitivity check (matching what the code actually does)
- A2: Updated CV table with proper predictive R² numbers (e.g., East weather: 0.911/0.900/0.885 vs old 0.917/0.907/0.895). Updated IS-OOS gap discussion (0.014–0.020, not 0.008–0.011)
- A3: Rewrote DM summary table to report wins in each direction separately (West ERA5 vs NARR: 8 signif ERA5 wins + 2 signif NARR wins, not "10/15 significant"). Fixed figure caption from "positive = ERA5 better" to "negative = ERA5 better"
- A4: Updated extreme temp section with held-out results and common reference. East: ERA5 advantage largest in cold (-0.008), not hot. West: largest in hot (-0.004)
- B1: Added trend term to both equations. Corrected CDH/HDH definition to grid-cell-level computation with population weighting (not threshold applied to BA-average temp). Added note that CDH and HDH can both be positive in the same hour
- B2: Reframed as "retrospective" comparison throughout. Title changed from "Forecasting" to "Modeling". Added explicit caveat that leave-one-year-out CV can train on future years. Removed operational forecasting implications
- B3: Softened spatial resolution claims throughout. Added caveat that products differ in assimilation, land-surface models, etc. Added suggestion for coarsening diagnostic. Noted terrain explanation is plausible but untested
- C: Narrowed novelty claim. Acknowledged prior outcome-based reanalysis comparisons exist
- D: Fixed spline robustness claim (20/25 positive, range -0.001 to +0.004, not "all 25" with range "0.002 to 0.005"). Fixed R² difference ranges (0.002–0.019, not 0.001–0.015). Fixed West climate model claim (ERA5 slightly ahead, not NARR). Fixed seasonal description (West: winter 12/15, not summer/fall emphasis). Added ERA5-Land citation (Muñoz-Sabater et al., 2021). Removed "sole metric in an earlier version" dissertation language

### 2026-10-15 — Pre-submission Polish
- Added explicit contribution paragraph at end of Introduction
- Added Burke, Hsiang & Miguel (2015, *Nature*) and Carleton & Hsiang (2016, *Science*) citations — canonical climate econometrics references
- Dell et al. (2012) now cited in text (was only in bibliography)
- Added JEL codes: Q41, Q54, C53
- Added sample size info: ~26,000 hourly observations per BA after alignment
- Added Data Availability statement with URLs for ERA5, NARR, MERRA2, EIA
- Referenced BA map (Figure A.1) from main text Data section
- Removed dissertation language ("An earlier version of this analysis...")
- Paper compiles cleanly at 22 pages

### 2026-10-15 — Embed Tables and Figures in paper.tex
- Added `\input` for 3 tables that were referenced but missing: `table_temp_summary.tex`, `table2_r2_east_weather.tex`, `table2_r2_west_weather.tex`
- Embedded 6 figures into the paper body:
  - `fig_temp_density.pdf` — temperature distributions (Section 3.2)
  - `fig2_r2_east_weather.pdf` — East IC R² by BA (Section 4.1)
  - `fig3_r2_west_weather.pdf` — West IC R² by BA (Section 4.1)
  - `fig7_dm_test.pdf` — DM test statistics (Section 4.3)
  - `fig_extreme_temp_rmse.pdf` — RMSE by temperature regime (Section 4.5)
- Embedded 2 figures in appendix:
  - `fig_ba_map_ids.pdf` — BA region map with sf_id labels
  - `fig_ba_map_best_dataset.pdf` — BA map colored by best-performing dataset
- All cross-references resolved; paper compiles cleanly at 21 pages

### 2026-10-04 — Initial Setup
- Created `Chapter3_Publication/` directory
- Created `IMPROVEMENT_PLAN.md` with detailed assessment and timeline
- Created this `CHANGELOG.md` to track all changes

### 2026-10-06 — Paper Draft (paper.tex)
- Created `paper.tex` — standalone journal article rewritten from Chapter 3

**Structural changes from dissertation:**
- Removed all chapter references ("Chapter 1", "Chapter 3")
- Added abstract with keywords
- Changed from "we" to "I" (solo-authored, though original had some "we" mixed in)
- Reorganized into standard journal structure: Intro → Methods → Data → Results → Discussion → Conclusion
- Split original "Data and Results" into separate Data and Results sections
- Added Appendix with BA mapping tables

**Content kept from original:**
- Introduction paragraphs on weather data in economics (lightly edited for flow)
- Literature review citations (Acevedo 2020, Mistry 2022, Sheridan 2020, Arshad 2021, Xu 2022, Kara 2024)
- Weather Model and Climate Model equations (Eq 1–2)
- CDH/HDH definitions
- Data descriptions for NARR, MERRA2, ERA5-land
- Population weighting methodology description
- West IC geographic discussion (mountains, plateaus, complex terrain)
- Core finding: ERA5 > NARR > MERRA2, consistent with spatial resolution
- Caveats: limited to US, limited to temperature, limited to this demand model

**New content added:**
- Methods section 2.2: Comparison metrics (OOS R², DM test, marginal weather contribution, RMSE)
- Section on sample alignment methodology
- Data section 3.2: Temperature comparison across datasets (correlations, bias)
- Results 4.2: Out-of-sample CV table for all 31 BAs (original only had BA1)
- Results 4.3: Diebold-Mariano test summary table
- Results 4.4: Sensitivity to spline specification (optimal vs fixed df=5)
- Results 4.5: Seasonal and extreme temperature analysis
- Expanded Discussion section with interpretation of West IC results
- BA identification tables in Appendix

**Writing style notes:**
- Kept original author's direct, concise writing style
- Avoided AI-style hedging and superlatives
- Did not add unnecessary qualifiers or overstate findings
- Preserved specific numerical results rather than vague claims

### 2026-10-05 — Final Methodology Improvements
- Updated `02_insample_r2.R` to use aligned data (`all_data_aligned.RDS`). Now ALL analysis scripts use consistent aligned samples.
- Created `08b_extreme_temp.R`: Extreme temperature analysis — RMSE by temperature regime (cold <0°C, mild 0-30°C, hot >30°C) and by quantile (bottom/top 5%). Key finding: ERA5's advantage is largest during extreme heat in West IC and extreme cold in East IC.
- Created `07b_ba_map.R`: BA map figures showing the 15 consolidated regions per interconnect, labeled with sf_id numbers. Second map colors BAs by best-performing dataset.
- Re-ran all tables and figures with fully consistent aligned data.

### 2026-10-05 — Publication Readiness Improvements
- Created `00b_ba_mapping.R`: Maps sf_id (1-15) to constituent utility names for both interconnects. Uses two-step lookup through aggregation IDs and EIA crosswalk. Generates LaTeX tables and CSV.
- Created `01c_temp_comparison.R`: Direct temperature comparison across datasets — summary stats, pairwise correlations (East: ERA5-NARR 0.984, ERA5-MERRA2 0.993; West: 0.984, 0.987), bias statistics (ERA5 ~0.7°C cooler than NARR in East), CDH/HDH correlations, density plots, scatter plots, and correlation heatmaps.
- Updated `03_cross_validation.R`, `04_diebold_mariano.R`, `05_seasonal_analysis.R`, `08_robustness.R` to use aligned data (`all_data_aligned.RDS`) instead of unaligned data, ensuring consistent sample sizes across all analyses.
- Re-ran all analysis scripts (02-08) with aligned data. Key results confirmed: ERA5 > NARR > MERRA2 in both in-sample and out-of-sample (OOS) metrics. DM tests: ERA5 significantly better than NARR in 14/15 East BAs, 10/15 West BAs. ERA5 significantly better than MERRA2 in all 30 BAs.

### 2026-10-04 — Methodology Improvements
- Created `01b_align_samples.R`: Aligns samples across all 3 datasets by restricting to the intersection of hours present in all datasets. Confirmed baseline R² is now exactly identical (0.66126760 for BA1 East across all 3 datasets).
- Created `02b_optimal_splines_comparison.R`: Re-runs the full comparison using published BA-specific optimal splines from Roberts et al. (2022) instead of fixed df=5. Adds "% of unexplained variance closed" metric and RMSE reduction analysis.
- Fixed `06_summary_tables.R`: Resolved `rbind` error caused by mismatched column names in DM test summary table.
- All 10 original scripts (00-08 + functions.R) verified to run successfully with correct data access.

### 2026-10-04 — Analysis Code Created
- Created `code/` directory with 10 R scripts (numbered 00-08 + functions.R)
- Created `output/tables/` and `output/figures/` directories
- Created `README.md` with full documentation of scripts and running order

**New analyses added (not in original Chapter 3):**
- `03_cross_validation.R`: Out-of-sample CV R² for ALL 31 BAs (original only did BA1)
- `04_diebold_mariano.R`: Statistical significance tests for forecast differences
- `05_seasonal_analysis.R`: Winter/Spring/Summer/Fall performance decomposition
- `08_robustness.R`: Spline DF sensitivity, peak/off-peak hours, RMSE ranking consistency

**Replicated and improved:**
- `02_insample_r2.R`: Replicates original analysis with cleaner code and ERCOT included
- `06_summary_tables.R`: LaTeX-formatted tables (original only had figures)
- `07_publication_figures.R`: Publication-quality figures with consistent styling

**Infrastructure:**
- `00_setup.R`: Centralized path config (original had hardcoded Windows paths)
- `01_load_data.R`: Unified data loading with validation checks
- `functions.R`: Shared utilities (DM test, CV, seasonal R², etc.)

---

*Format: Each entry should include the date, a brief description of the change, the file(s) modified, and the rationale.*
