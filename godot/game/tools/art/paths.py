"""Where the picture scripts read and write. GAME: this game's folder. WORK: scratch space for big pictures (raw/, hi/, out/),
not kept in git. FONTS / ESR: downloaded fonts (SIL OFL) and Real-ESRGAN ncnn models (BSD-3). Set ART_WORK to move them."""
import os
GAME=os.path.abspath(os.path.join(os.path.dirname(__file__),'..','..'))+'/'
WORK=os.environ.get('ART_WORK',os.path.join(os.path.dirname(os.path.abspath(__file__)),'work'))+'/'
FONTS=WORK+'fonts/'
ESR=WORK+'esr/'
