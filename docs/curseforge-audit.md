# CurseForge audit

Every change made to this project's CurseForge pages through the browser: the plan, the backup, the approvals, what was done and the review. Append only; entries are kept at least 2 weeks (wow-mod-seo `references/curseforge-ui.md` §5).

## 2026-12-19: gallery, description and listing settings (plan section 5)

- **Plan:** CurseForge update plan page, section 5 (project 1840874):
  - 5.1.1 delete gallery image `results-png.png`
  - 5.1.2 delete gallery image `tooltip-png.png`
  - 5.1.3 delete gallery image `source-menu-png.png`
  - 5.1.4 delete gallery image `spec-menu-png.png`
  - 5.1.5 delete gallery image `bags-png.png`
  - 5.2.1 upload `01 - results.png`: title "Gear upgrades near vendor price", caption "Gear upgrades priced near vendor value, best value first, with net cost and upgrade %.", featured
  - 5.2.2 upload `02 - tooltip.png`: title "Row tooltip", caption "Hover a row for the item, its vendor price and its upgrade size."
  - 5.2.3 upload `03 - source-menu.png`: title "BiS source menu", caption "Pick ItemTree, Pawn, LootOptimizer Forever or Forever Leveling BiS to judge upgrades."
  - 5.2.4 upload `04 - spec-menu.png`: title "Spec menu", caption "Auto follows your talents, or pick the spec to shop for."
  - 5.2.5 upload `05 - bags.png`: title "Bags by cost per extra slot", caption "Bigger bags too, cheapest per extra slot first."
  - 5.2.6 upload `06 - tour.gif`: title "Two-minute demo tour", caption "The tour (`/basement demo`): gear upgrades beside the AH, bags, then the SkillUp list. Everything in it is made up."
  - 5.2.7 upload `07 - skillup-list.png`: title "SkillUp list", caption "The SkillUp list: what your tracked SkillUp Forever routes still need, at live AH prices under your limit."
  - 5.2.8 upload `08 - skillup-tooltip.png`: title "SkillUp list row tooltip", caption "Hover a row: what SkillUp plans, your limit, and how many are listed under it."
  - 5.2.9 upload `09 - skillup-buy.png`: title "One click per purchase", caption "One click per purchase: the first gets the AH's price, the second (Confirm) buys."
  - 5.3.1 replace the description with the approved text (15,346 characters; shown as a diff against the live text)
  - 5.4.1 Summary (CurseForge project settings): change to "Finds gear upgrades on the Auction House listed at or near vendor price, judged by Pawn, LootOptimizer Forever, Forever Leveling BiS or ItemTree. Also shops SkillUp Forever's reagent list under a price cap." (live summary omits ItemTree and SkillUp).
  - 5.4.2 Relations: add Optional dependency SkillUp Forever
  - 5.4.3 Relations: add Optional dependency ItemTree
  - 5.4.4 Relations: add Optional dependency Pawn
  - 5.4.5 Relations: add Optional dependency LootOptimizer Forever
  - 5.4.6 Relations: add Optional dependency Forever Leveling BiS
- **Approved:** 21 of 21 rows ticked on the plan page and "Proceed with UI driven update" clicked 2026-12-19 18:51 UTC (ticked content matched each row's hash). Then every row of sections 3-15 was approved in chat: "Ok all are approved, run them all then give me the validation page".
- **Backup:** `docs/curseforge-backup/2026-12-19/`: the live description, gallery (images, titles, captions, featured), relations and general settings as read at 19:24 UTC, before any change.
- **Done (2026-12-19, after the backup above; finished by 20:10 UTC):** signed in and on project 1840874 checked first; then:
  - 5.1.1-5.1.5 deleted 5
  - 5.2.1-5.2.5, 5.2.7-5.2.9 uploaded 8; titles, captions, featured read back twice
  - 5.3.1 description saved; words and URLs match after reload
  - 5.4.1 summary saved; reload shows it
  - 5.4.2-5.4.6 relations: SkillUp Forever, ItemTree, Pawn, LootOptimizer Forever, Forever Leveling BiS (Optional); reload lists all 5
- **Not done:** 5.2.6 tour.gif (2.4 MB): the media uploader drops it without sending a request (size limit, apparently 2 MB). Not uploaded; the gallery has 8 images, so 07-09 sit at positions 6-8 Retried twice more at 21:00 UTC: same result.
- **Validation:** pending: the validation page, checked in incognito.

## 2026-12-20: smaller tour GIF (plan row 5.2.10)

- **Plan:** CurseForge update plan page, new row 5.2.10 (project 1840874), replacing the skipped 5.2.6:
  - upload `06 - tour-small.gif` (0.88 MB; the 2.4 MB tour with repeated frames merged, same size, length and slides): title "Two-minute demo tour", caption "The tour (`/basement demo`): gear upgrades beside the AH, bags, then the SkillUp list. Everything in it is made up."
  - then Reorder gallery so it sits 6th, after "Bags by cost per extra slot" and before "SkillUp list".
- **Approved:** row 5.2.10 ticked on the plan page (saved 00:38 UTC) and "Proceeded" in chat. The page saved no new Proceed record (the stored one is still the 2026-12-19 one), so the approval is the saved tick plus the chat message.
- **Backup:** `docs/curseforge-backup/2026-12-20/state.json`: the gallery (ids, titles, featured, files) as read at 00:39 UTC, before the change. Nothing was deleted, so no images needed saving.
- **Done (finished by 00:42 UTC):** signed in and on project 1840874 checked first; then:
  - uploaded the GIF; the CDN copy is byte-identical to the file
  - title and caption set and read back
  - Reorder gallery: first drag picked the wrong card, cancelled without saving; second drag put the tour 6th; Done saved it, and a reload shows the order 01-05, tour, 07-09
- **Not done:** nothing.
- **Validation:** pending: the validation page, checked in incognito.

## 2026-12-20: GitHub social link and source (plan section 16)

- **Plan:** CurseForge update plan page, section 16 "GitHub links" (project 1840874): General → Social Links → Add Socials → Github: https://github.com/MatthewSokol/BargainBasement; Source → Source Code: GitHub, https://github.com/MatthewSokol/BargainBasement; Automatic Packaging stays "No automatic packaging". The repo was private; it was made public 2026-12-20 on the user's go-ahead in chat ("Yes, make public"), after a privacy scan of its files, full history, issues, PRs and every committed image (Windows OCR) found no real names, emails, paths or secrets.
- **Approved:** all 15 rows of section 16 ticked and "Proceed with UI driven update" clicked 2026-12-20 17:58 UTC (ticked content matched each row's hash).
- **Backup:** `docs/curseforge-backup/2026-12-20/links.json`: social links and source settings as read at 17:58 UTC, before the change (no social links; source not public).
- **Done (2026-12-20, finished by 18:07 UTC):** sign-in checked first; social link added and General saved ("Changes saved successfully"); source set to GitHub with the repo URL and saved. Read back: social link GitHub (type 13) https://github.com/MatthewSokol/BargainBasement; source host GitHub, https://github.com/MatthewSokol/BargainBasement, no automatic packaging.
- **Not done:** nothing.
- **Validation:** pending: the validation page, checked in incognito.
