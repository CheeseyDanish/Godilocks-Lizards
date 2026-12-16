# 2026-12-16: puzzles feel brute-forceable

- Question: the player solves most puzzles by trying tiles; how do we make them need reasoning? Mode: deep.
- Diagnosis (measured): 16 of 24 chapter move-in levels have exactly as many suitable spots as animals; all 160 endless move-in puzzles need only "this is the only spot". Animals in move-in mode don't change the board, so each is a separate check. Faces show at once, boards have 3-15 open tiles, undo is free.
- Conclusion: make placements interact (animals and pieces in one tray), select puzzles by reasoning depth, and in hard steps give only a count of unhappy animals.
- Evidence: see sources.md (Breath of the Wild, depth-with-least-complexity, Baba Is You, Hitman GO, Golden Idol, Islands of Insight, Sudoku research, Tents, Hexcells).
- Next to try: (1) generate ~50 mixed puzzles and grade them; if most still need only the easiest step, selection by reasoning must come with it. (2) a hard step with only a count of unhappy animals. (3) a reasoning floor per endless step.
- Gaps: no maker interviews for Hexcells or Tents in GameGene; original interviews not opened directly.
