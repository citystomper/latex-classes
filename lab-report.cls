%% lab-report.cls -- lab report class for LuaLaTeX/XeLaTeX with biber.
%% Derived from the Cambridge University Press "Data/Math" journal template
%% (CUP-JNL-DTM.cls, LPPL 1.3c, available from CUP's author templates):
%% reduced to its layout and adapted for lab reports.
%% The shared style (fonts, title block, headings, ...) is in lr-core.sty;
%% this file only adds what is specific to the lab report.
%%
%% Copyright (C) 2026 citystomper
%% This work may be distributed and/or modified under the conditions of the
%% LaTeX Project Public License, version 1.3c or later (see LICENSE).
\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{lab-report}[2026/11/29 v4.0 Lab report in CUP layout]

% ============================================================================
%  1. Base class, options and shared style
% ============================================================================
\DeclareOption*{\PassOptionsToClass{\CurrentOption}{article}}
\ProcessOptions\relax
\LoadClass[a4paper,10pt,oneside]{article}
% Before the geometry: heightrounded needs the final \baselineskip.
\RequirePackage{lr-core}

% ============================================================================
%  2. Page layout
% ============================================================================
\RequirePackage[
  a4paper,
  hmargin    = 0.1111\paperwidth,  % 1/9
  vmargin    = 0.1111\paperheight, % 1/9
  headheight = 12pt,
  headsep    = 19.5pt,
  footskip   = 0.0556\paperheight, % 1/18: middle of the bottom margin
  heightrounded,
]{geometry}

% ============================================================================
%  3. Running heads
% ============================================================================
\def\ps@report{%
  \def\@oddhead{\headerfont\textit{\leftmark}\hfill\textit{\@shorttitle}}%
  \def\@oddfoot{\headerfont\hfil\thepage\hfil}%
  \let\@evenhead\@oddhead
  \let\@evenfoot\@oddfoot
  \let\@mkboth\@gobbletwo % ToC/bibliography must not set running-head marks
  \def\sectionmark##1{\markboth{##1}{##1}}%
  \let\subsectionmark\@gobble}

% ============================================================================
%  4. Table of contents
% ============================================================================
\renewcommand\@pnumwidth{1.55em}
\renewcommand\@tocrmarg{2.55em}
\renewcommand\@dotsep{4.5}
\setcounter{tocdepth}{2}
\renewcommand\tableofcontents{%
  \section*{\contentsname}%
  \begingroup\parskip\z@\vskip6pt\@starttoc{toc}\endgroup}
\renewcommand*\l@section[2]{%
  \ifnum \c@tocdepth >\z@
    \addpenalty\@secpenalty
    \addvspace{0em}%
    \setlength\@tempdima{1.5em}%
    \begingroup
      \parindent \z@ \rightskip \@pnumwidth
      \parfillskip -\@pnumwidth
      \leavevmode \bfseries
      \advance\leftskip\@tempdima
      \hskip -\leftskip
      #1\nobreak\hfil \nobreak\hb@xt@\@pnumwidth{\hss #2}\par
    \endgroup
  \fi}
\renewcommand*\l@subsection{\@dottedtocline{2}{1.5em}{2.3em}}
\renewcommand*\l@subsubsection{\@dottedtocline{3}{3.8em}{3.2em}}
\renewcommand*\l@paragraph{\@dottedtocline{4}{7.0em}{4.1em}}
\renewcommand*\l@subparagraph{\@dottedtocline{5}{10em}{5em}}

% ============================================================================
\pagestyle{report}

\endinput
