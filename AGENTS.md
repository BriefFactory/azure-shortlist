Keep the tracker local to the browser. Use sample jobs for tests and screenshots. Do not commit personal files, local credentials or Terraform state.

Write plainly. Apply baihua and anti-vibe-writing when available. Preserve measurements, limitations, and AI attribution. Run `python3 scripts/check-prose.py` after editing text. It flags common filler and stray citation markup. Review meaning and accuracy by hand.

Run `bash scripts/verify.sh` before submitting changes. The checks require Python, Terraform and Helm. They install provider plugins and do not create cloud resources. Distinguish local tests from the Azure runs in the evidence folder.

Use Slop Cop for the final code, design and copy review. Check storage errors, empty states and deployment failure paths. Keep the review separate from live tests.
