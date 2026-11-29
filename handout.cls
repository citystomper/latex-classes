%% handout.cls -- document class with a margin column for side notes,
%% margin figures and captions, in the style of lab-report.
%% Layout inspired by Edward Tufte's handouts; the code is written from
%% scratch on top of core.sty. Needs LuaLaTeX (margin layout in
%% handout.lua).
%%
%% Copyright (C) 2026 citystomper
%% This work may be distributed and/or modified under the conditions of the
%% LaTeX Project Public License, version 1.3c or later (see LICENSE).
\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{handout}[2026/11/29 v0.1 Handout with margin column]

% ============================================================================
%  1. Base class, options and shared style
% ============================================================================
% Class options (key=value):
%   margintoc              table of contents in the margin, level with
%                          the title (below a large logo)
%   margincites=first      reference in the margin at the first citation
%                          of a source (default),
%              =all        at every citation,
%              =none       never (only the number in the text);
%                          \sidecite always puts it there
%   margincitestyle=short  "[1] First author et al., Title, Year" (default)
%                  =full   the entry as in the bibliography
% Other options go to the article class.
\newif\iflr@margintoc
\def\lr@margincites{first}
\def\lr@margincitestyle{short}
\DeclareKeys[handout]{
  margintoc.if          = lr@margintoc,
  margincites.store     = \lr@margincites,
  margincitestyle.store = \lr@margincitestyle,
  unknown.code          = \PassOptionsToClass{\CurrentOption}{article},
}
\ProcessKeyOptions[handout]
% \lr@checkchoice{option}{value}{allowed values}
\newcommand\lr@checkchoice[3]{%
  \edef\@tempa{\noexpand\in@{,#2,}{,#3,}}\@tempa
  \ifin@\else
    \ClassError{handout}{Unknown value `#2' for option #1}
      {Allowed values: #3.}%
  \fi}
\lr@checkchoice{margincites}{\lr@margincites}{none,first,all}
\lr@checkchoice{margincitestyle}{\lr@margincitestyle}{short,full}
\LoadClass[a4paper,10pt,oneside]{article}
\ifdefined\directlua\else
  \ClassError{handout}{This class needs LuaLaTeX}
    {Compile the document with lualatex.}
\fi
% Before the geometry: heightrounded needs the final \baselineskip.
\RequirePackage{core}

% ============================================================================
%  2. Page layout
% ============================================================================
% Left, top and bottom margins as in lab-report (1/9 of the page). The text
% column is ~107mm (65-70 characters a line); text and margin column
% together are as wide as the text of lab-report.
\RequirePackage[
  a4paper,
  left           = 0.1111\paperwidth,
  textwidth      = 107mm,
  marginparsep   = 8mm,
  marginparwidth = 50mm,
  vmargin        = 0.1111\paperheight,
  headheight     = 12pt,
  headsep        = 19.5pt,
  footskip       = 0.0556\paperheight,
  heightrounded,
]{geometry}

% Text column plus margin column.
\newcommand\lr@fullwidth{\dimexpr\textwidth+\marginparsep+\marginparwidth\relax}
\newcommand\lr@overhang{\dimexpr\marginparsep+\marginparwidth\relax}

% Title block in the text column; info line and logo span both columns,
% so the logo sits at the top of the margin column.
\renewcommand\lr@headwidth{\lr@fullwidth}
\renewcommand\lr@logomaxwidth{\marginparwidth}
% The logo marks its height as blocked for the margin column (section 4),
% so that a large logo reaching into the text area pushes margin material
% below it.
\let\lr@includelogo@\lr@includelogo
\renewcommand\lr@includelogo{%
  \vbox{\directlua{handoutmargin.blockstart()}%
    \hbox{\lr@includelogo@}%
    \directlua{handoutmargin.blockend()}}}

% ============================================================================
%  3. Running heads
% ============================================================================
% Head and foot span both columns.
\newcommand\lr@fullline[1]{\rlap{\hb@xt@\lr@fullwidth{#1}}\hfil}
\def\ps@handout{%
  \def\@oddhead{\lr@fullline{\headerfont\textit{\leftmark}\hfill\textit{\@shorttitle}}}%
  \def\@oddfoot{\lr@fullline{\headerfont\hfil\thepage\hfil}}%
  \let\@evenhead\@oddhead
  \let\@evenfoot\@oddfoot
  \let\@mkboth\@gobbletwo
  \def\sectionmark##1{\markboth{##1}{##1}}%
  \let\subsectionmark\@gobble}
% Title page: head from core.sty, page number centred like on the other pages.
\let\lr@ps@titlepage\ps@titlepage
\def\ps@titlepage{%
  \lr@ps@titlepage
  \def\@oddfoot{\if@titlepage\else\lr@fullline{\headerfont\hfil\thepage\hfil}\fi}%
  \let\@evenfoot\@oddfoot}

% ============================================================================
%  4. Margin column
% ============================================================================
% Everything in the margin is an "item": a box typeset where it is called,
% plus an invisible marker at that point of the text. When a page is
% shipped out, handout.lua reads the positions of the markers on the
% page and arranges all items in the margin without overlaps:
%   - captions stay beside their figure or table (pinned),
%   - notes keep their order and are pushed down, or up at the page
%     bottom; what does not fit moves to the next page,
%   - full-width text and figures keep the margin beside them free.
% This works anywhere, also inside tables, minipages and floats.
%
% handout.lua is looked up like a TeX file, so it is found wherever the
% class is (require() searches the Lua path, which may not include it).
\IfFileExists{handout.lua}
  {\directlua{dofile(kpse.find_file("handout.lua", "tex"))}}
  {\ClassError{handout}{handout.lua not found}
     {Put handout.lua next to handout.cls.}}
\directlua{if not handoutmargin then
  tex.error("Class handout Error: handout.lua did not load") end}

\newcommand\lr@marginfont{\normalfont\smallprintfont}
\RequirePackage{ragged2e}
\newcommand\lr@marginsetup{%
  \hsize\marginparwidth \linewidth\hsize
  \lr@marginfont\RaggedRight
  \parindent\z@ \parskip\z@ \everypar{}}
\newdimen\lr@marginpush % least distance between two items
\lr@marginpush=7pt

\newcount\lr@itemid
\newbox\lr@itembox
% \lr@additem{mode}{offset}{pinned: true/false}{content}
%   mode base: first baseline of the item on the line of the call;
%   mode top:  top of the item at the marker. offset > 0 moves it down.
\newcommand\lr@additem[4]{%
  \global\advance\lr@itemid\@ne
  \setbox\lr@itembox\vbox{\lr@marginsetup#4}%
  \directlua{handoutmargin.store(\the\lr@itemid, \number\lr@itembox, "#1",
    \number\dimexpr#2\relax, #3)}%
  \directlua{handoutmargin.mark(\the\lr@itemid)}}
% \lr@tomargin{offset}{content}: a note at the current point of the text.
\newcommand\lr@tomargin[2]{%
  \ifvmode\lr@additem{top}{#1}{false}{#2}\else\lr@additem{base}{#1}{false}{#2}\fi}

\AddToHook{shipout/before}{%
  \directlua{handoutmargin.shipout(\number\ShipoutBox,
    \number\dimexpr\topmargin+\headheight+\headsep\relax,
    \number\dimexpr\topmargin+\headheight+\headsep+\textheight\relax,
    \number\dimexpr\oddsidemargin+\textwidth+\marginparsep\relax,
    \number\lr@marginpush)}}
% Margin material that did not fit on the last page gets pages of its own
% rather than being lost.
\newcommand\lr@flushmargin{%
  \directlua{if handoutmargin.pending() then
    tex.sprint("\string\\csname lr@marginpage\string\\endcsname") end}}
\newcommand\lr@marginpage{%
  \ClassWarningNoLine{handout}{Added a page for margin notes that did
    not fit on the last page}%
  % \c@page is not always stepped after the last page: continue from the
  % number of the page shipped last
  \global\c@page\numexpr\lr@lastpage+1\relax
  \null\clearpage\lr@flushmargin}
\newcommand\lr@lastpage{0}
\AddToHook{shipout/before}{\xdef\lr@lastpage{\the\c@page}}
\AddToHook{enddocument/afterlastpage}{\lr@flushmargin\directlua{handoutmargin.finish()}}

% ---- Side notes and margin notes -------------------------------------------
% \sidenote[offset]{text}: numbered note in the margin; shares its counter
% with \footnote, which becomes a side note too.
% \marginnote[offset]{text}: the same without number (\marginpar too).
\newcounter{lr@sidenote} % unique link targets
\newcommand\lr@notemark[1]{\textsuperscript{#1}}
\NewDocumentCommand\sidenote{O{0pt} +m}{%
  \stepcounter{footnote}\stepcounter{lr@sidenote}%
  \edef\lr@sntarget{lr@sidenote.\the\value{lr@sidenote}}%
  \edef\lr@snnum{\thefootnote}%
  \hyperlink{\lr@sntarget}{\lr@notemark{\lr@snnum}}%
  \lr@tomargin{#1}{%
    \leavevmode\raisebox{\ht\strutbox}[0pt][0pt]{\hypertarget{\lr@sntarget}{}}%
    \lr@notemark{\lr@snnum}\kern.1em#2}}
\NewDocumentCommand\marginnote{O{0pt} +m}{\lr@tomargin{#1}{#2}}
\renewcommand\marginpar[2][]{\marginnote{#2}}
\renewcommand\footnote{\sidenote}
\renewcommand\footnotetext[1]{%
  \lr@tomargin{0pt}{\lr@notemark{\thefootnote}\kern.1em#1}}

% ---- Citations in the margin -------------------------------------------------
% Every citation command (\cite, \parencite, \textcite, ...) prints the
% number in the text as usual. Depending on the option margincites, the
% reference of each cited source also goes into the margin, beside the
% line of the citation. \sidecite<offset>[prenote][postnote]{keys} does
% this always.
\newif\iflr@inmargin   % no margin references from inside the margin
\newif\iflr@forcecite  % set by \sidecite
\def\lr@citeoffset{0pt}
\g@addto@macro\lr@marginsetup{\lr@inmargintrue}

% "[1] " written out, outside biblatex's punctuation tracking: so no unit
% punctuation follows it, and the brackets stay square (\mkbibbrackets
% would give round ones inside the brackets of the citation).
\newcommand\lr@refnumber{%
  [\iffieldundef{labelprefix}{}{\thefield{labelprefix}}%
   \thefield{labelnumber}]\space}
% "[1] Family et al., Title, Year"
\DeclareNameFormat{lr@firstfamily}{%
  \ifnumequal{\value{listcount}}{1}{%
    \namepartfamily
    \ifnumgreater{\value{listtotal}}{1}
      {\addspace et~al\adddot}
      {\ifmorenames{\addspace et~al\adddot}{}}}{}}% "and others" in bib file
\newcommand\lr@shortref{%
  \lr@refnumber
  \ifnameundef{labelname}{}{%
    \printnames[lr@firstfamily][1-99]{labelname}%
    \setunit{\addcomma\space}}%
  \iffieldundef{title}{}{\printfield[citetitle]{title}\setunit{\addcomma\space}}%
  \printfield{year}%
  \finentry}
% The entry as in the bibliography.
\newcommand\lr@fullref{%
  \lr@refnumber
  \usedriver{\DeclareNameAlias{sortname}{default}}{\thefield{entrytype}}}

\newcommand\lr@marginref{%
  \lr@tomargin{\lr@citeoffset}{%
    \ifdefstring{\lr@margincitestyle}{full}{\lr@fullref}{\lr@shortref}}}
% Sources already in the margin: own lists, since numeric \textcite runs
% through its keys twice (which also confuses biblatex's tracker).
%   \lr@citedkeys  all sources so far
%   \lr@thiscite   the sources of the current citation command
\def\lr@citedkeys{}
\def\lr@thiscite{}
\AtEveryCite{\gdef\lr@thiscite{}}
\AtEveryCitekey{%
  \iflr@inmargin\else
    \edef\lr@key{\thefield{entrykey}}%
    \xifinlist{\lr@key}{\lr@thiscite}{}{\lr@citekey}%
  \fi}
% Margin reference for source \lr@key, if the options ask for one.
\newcommand\lr@citekey{%
  \listxadd\lr@thiscite{\lr@key}%
  \xifinlist{\lr@key}{\lr@citedkeys}%
    {\iflr@forcecite
       \lr@marginref
     \else
       \ifdefstring{\lr@margincites}{all}{\lr@marginref}{}%
     \fi}%
    {\listxadd\lr@citedkeys{\lr@key}%
     \iflr@forcecite
       \lr@marginref
     \else
       \ifdefstring{\lr@margincites}{none}{}{\lr@marginref}%
     \fi}}

\NewDocumentCommand\sidecite{D<>{0pt} o o m}{%
  \begingroup
    \lr@forcecitetrue \def\lr@citeoffset{#1}%
    \IfNoValueTF{#2}{\cite{#4}}%
      {\IfNoValueTF{#3}{\cite[#2]{#4}}{\cite[#2][#3]{#4}}}%
  \endgroup}

% The bibliography runs over text and margin column.
\NewCommandCopy\lr@printbibliography\printbibliography
\RenewDocumentCommand\printbibliography{O{}}{%
  \begin{fullwidth}\lr@printbibliography[#1]\end{fullwidth}}

% ---- Captions in the margin ----------------------------------------------------
\DeclareCaptionFont{lrmargin}{\lr@marginfont}
\newcommand\lr@margincaptionsetup{%
  \captionsetup{font=lrmargin, justification=RaggedRight,
    singlelinecheck=false, position=top, skip=0pt}}

% Height of a capital in the main text and in the margin: tops of margin
% figures and captions are aligned with it.
\newdimen\lr@capheight
\newdimen\lr@margincapheight
\AtBeginDocument{%
  \settoheight\lr@capheight{\normalfont\normalsize H}%
  \settoheight\lr@margincapheight{\lr@marginfont H}}

% ---- Margin figures and tables -----------------------------------------------
% \begin{marginfigure}[offset] ... \caption{...} \end{marginfigure}
% The top of the figure is aligned with the capitals of the line.
\newcommand\lr@marginfloat[2]{% #1 = figure/table, #2 = offset
  \def\lr@mfoffset{#2}%
  \setbox\lr@itembox\vbox\bgroup
    \lr@marginsetup
    \def\@captype{#1}%
    \lr@margincaptionsetup
    \captionsetup{skip=4pt}}
\newcommand\lr@endmarginfloat{%
  \egroup
  \global\advance\lr@itemid\@ne
  \directlua{handoutmargin.store(\the\lr@itemid, \number\lr@itembox, "top",
    \number\dimexpr\lr@mfoffset-\lr@capheight\relax, false)}%
  \directlua{handoutmargin.mark(\the\lr@itemid)}}
\NewDocumentEnvironment{marginfigure}{O{0pt}}
  {\lr@marginfloat{figure}{#1}}{\lr@endmarginfloat}
\NewDocumentEnvironment{margintable}{O{0pt}}
  {\lr@marginfloat{table}{#1}}{\lr@endmarginfloat}

% ---- Figures and tables in the text column -----------------------------------
% The float content stays in the text column; \caption goes into the
% margin beside it, the top of its capitals level with the top of the
% content.
\newsavebox\lr@floatbox
\newsavebox\lr@capbox
\newcount\lr@capid
\NewDocumentCommand\lr@margincaption{o +m}{%
  % captions of subfigures/subtables stay where they are
  \ifx\@captype\lr@floatcaptype
    \expandafter\@firstoftwo
  \else
    \expandafter\@secondoftwo
  \fi
  {\lr@margincaptionbox{#1}{#2}}
  {\IfNoValueTF{#1}{\lr@origcaption{#2}}{\lr@origcaption[#1]{#2}}}}
\newcommand\lr@margincaptionbox[2]{%
  \global\setbox\lr@capbox\vbox{%
    \lr@marginsetup
    \lr@margincaptionsetup
    \IfNoValueTF{#1}{\lr@origcaption{#2}}{\lr@origcaption[#1]{#2}}%
    % what a following \label needs: number, link target, counter (for
    % cleveref's "Abbildung") and caption text (for \nameref)
    \global\let\lr@caplabel\@currentlabel
    \global\let\lr@capHref\@currentHref
    \global\let\lr@capcounter\@currentcounter
    \global\let\lr@capcref\cref@currentlabel
    \global\let\lr@capname\@currentlabelname}%
  \let\@currentlabel\lr@caplabel
  \let\@currentHref\lr@capHref
  \let\@currentcounter\lr@capcounter
  \let\cref@currentlabel\lr@capcref
  \let\@currentlabelname\lr@capname}
\newcommand\lr@floatbegin{%
  \global\setbox\lr@capbox\box\voidb@x
  \let\lr@floatcaptype\@captype
  \let\lr@origcaption\caption
  \let\caption\lr@margincaption
  \setbox\lr@floatbox\vbox\bgroup
    \hsize\textwidth \linewidth\hsize \@parboxrestore}
\newcommand\lr@floatend{%
  \egroup
  \ifvoid\lr@capbox\else
    \global\advance\lr@itemid\@ne
    \directlua{handoutmargin.store(\the\lr@itemid, \number\lr@capbox, "base",
      \number\lr@margincapheight, true)}%
    \directlua{handoutmargin.mark(\the\lr@itemid)}%
  \fi
  \box\lr@floatbox}
\renewenvironment{figure}[1][tbp]
  {\@float{figure}[#1]\lr@floatbegin}{\lr@floatend\end@float}
\renewenvironment{table}[1][tbp]
  {\@float{table}[#1]\lr@floatbegin}{\lr@floatend\end@float}

% figure*/table*: content and caption over the full width; the margin
% beside them stays free.
\newcommand\lr@fullfloatbegin{%
  \setbox\lr@floatbox\vbox\bgroup
    \hsize\lr@fullwidth \linewidth\hsize \@parboxrestore}
\newcommand\lr@fullfloatend{%
  \egroup
  \directlua{handoutmargin.blockstart()}%
  \hb@xt@\textwidth{\box\lr@floatbox\hss}%
  \directlua{handoutmargin.blockend()}}
\renewenvironment{figure*}[1][tbp]
  {\@float{figure}[#1]\lr@fullfloatbegin}{\lr@fullfloatend\end@float}
\renewenvironment{table*}[1][tbp]
  {\@float{table}[#1]\lr@fullfloatbegin}{\lr@fullfloatend\end@float}

% ---- Text over the full width --------------------------------------------------
\newenvironment{fullwidth}
  {\par\directlua{handoutmargin.blockstart()}%
   \list{}{\leftmargin\z@ \rightmargin-\lr@overhang
     \listparindent\parindent \itemindent\parindent
     \parsep\parskip \topsep\z@ \partopsep\z@}%
   \item\relax}
  {\endlist\par\directlua{handoutmargin.blockend()}}

% ============================================================================
%  5. Table of contents in the margin
% ============================================================================
% \margintoc[offset]: heading and sections with page numbers, the heading
% on the line where it is called.
\RequirePackage{etoc}
\newcommand\lr@margintocentry{%
  \begingroup
    \leftskip1.6em \rightskip\@pnumwidth \@plus 3em
    \parfillskip-\@pnumwidth
    \noindent\hskip-\leftskip\hb@xt@\leftskip{\etocnumber\hss}%
    \etocname\nobreak\hfill\nobreak\hb@xt@\@pnumwidth{\hss\etocpage}\par
  \endgroup}
\newcommand\margintoc[1][0pt]{%
  \lr@tomargin{#1}{%
    {\bfseries\contentsname\par}%
    \vskip3pt
    \etocsetnexttocdepth{section}%
    \etocsettocstyle{}{}%
    \etocsetstyle{section}{}{}{\lr@margintocentry}{}%
    \tableofcontents}}
% With the option margintoc the heading of the contents is level with the
% title; a logo reaching down that far pushes it below (see the margin
% column). Without \maketitle it goes beside the first \section instead.
\newif\iflr@tocplaced
\newcommand\lr@placetoc{%
  \iflr@tocplaced\else\global\lr@tocplacedtrue\margintoc\fi}
\iflr@margintoc
  \renewcommand\lr@titlehook{\leavevmode\lr@placetoc}
  % the first paragraph a \section starts is its heading
  \AddToHook{begindocument/end}{%
    \AddToHookNext{cmd/section/before}{\AddToHookNext{para/begin}{\lr@placetoc}}}
\fi

% ============================================================================
\pagestyle{handout}

\endinput
