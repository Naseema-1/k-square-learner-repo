# FDE Level-Up Program (Ksquare): code

**New here?** Use the setup guide shared in the cohort channel. The program runs on AWS.

| Folder | What it is |
|---|---|
| `claims-app/` | ClaimDesk, the claims app for Meridian Mutual (Project 1, Days 1 to 22) |
| `warmup/`, `server/` | Day 3: Terraform files for one bucket, and for one small server running ClaimDesk |
| `days/` | The task for each day (what to build and how it is checked) |

Every day has two Git tags: `day-NN-start` (where the day begins) and `day-NN-solution` (a working answer). The next day always starts from the previous day's solution, so nobody carries yesterday's gaps forward.

```bash
git fetch --tags
git checkout day-01-start
```
