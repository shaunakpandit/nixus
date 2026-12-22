"""Find ebooks that are unpleasant to read: bold or tiny body text, odd spacing, no chapter list, OCR damage,
scanned PDFs, samples, or a different book than the one asked for.

  ebook-audit PATH...   audit files, or every EPUB and PDF under a folder; exits 1 if any should be replaced
  (Shelfmark hook)      Shelfmark runs it on each download with a JSON payload on stdin. A rejected download is
                        moved to $EBOOK_AUDIT_DIR/rejected and the exit status fails it, so Shelfmark tries the next
                        release. Every verdict is logged to $EBOOK_AUDIT_DIR/log.tsv with its source.
"""

import collections
import datetime
import html
import io
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import zipfile
import zlib

# Problems that change how the book reads. A missing cover, a book in one big file, or block paragraphs (spaced,
# not indented, normal in technical books) are livable.
REJECT = {
    "bold body text", "italic body text", "centred or right-aligned body text", "fixed font size",
    "tiny or huge body font", "blank line between every paragraph", "odd line spacing",
    "empty paragraphs used as spacing", "line breaks inside paragraphs", "paragraphs split mid-sentence",
    "hyphenation breaks", "garbled characters", "site watermark in text", "no table of contents",
    "scanned images, little text", "possibly a sample", "pdf without text layer", "broken epub",
    "a different book", "format the audit can't read",
}
# Ebook formats the audit can't open, so it can't tell a sample or the wrong book either: never accepted.
UNREADABLE_FORMATS = (".azw3", ".azw", ".mobi", ".kfx", ".prc", ".fb2", ".djvu", ".lit", ".rtf", ".txt", ".doc", ".docx")
# Never worth keeping. Anything else in REJECT is accepted once a title has been rejected this many times, since a
# flawed copy beats Shelfmark running out of releases and the book never arriving.
UNUSABLE = {"a different book", "broken epub", "possibly a sample", "pdf without text layer", "scanned images, little text",
            "format the audit can't read"}
TRIES_BEFORE_SETTLING = 3  # failed releases Shelfmark has recorded for the request


def read(zip_file, name):
    return zip_file.read(name).decode("utf-8", "ignore")


def text_of(fragment):
    return html.unescape(re.sub(r"<[^>]+>", " ", fragment))


def css_rules(css):
    """{selector: {property: value}} for the simple selectors converters write (p, .c, p.c, body)."""
    rules = collections.defaultdict(dict)
    for selectors, body in re.findall(r"([^{}@]+)\{([^}]*)\}", re.sub(r"/\*.*?\*/", "", css, flags=re.S)):
        declarations = {
            key.strip().lower(): value.strip().lower()
            for key, _, value in (part.partition(":") for part in body.split(";"))
            if value.strip()
        }
        for selector in selectors.split(","):
            rules[selector.strip()].update(declarations)
    return rules


def paragraph_style(rules, attributes, inner):
    # Alignment isn't inherited from body: retail books often centre body, and readers apply their own.
    style = {**{k: v for k, v in rules.get("body", {}).items() if k != "text-align"}, **rules.get("p", {})}
    classes = re.search(r'class="([^"]*)"', attributes)
    for name in classes.group(1).split() if classes else []:
        style.update(rules.get(f".{name}", {}))
        style.update(rules.get(f"p.{name}", {}))
    inline = re.search(r'style="([^"]*)"', attributes)
    if inline:
        style.update(css_rules(f"x{{{inline.group(1)}}}")["x"])
    # A paragraph whose whole text sits in one <b>, <i> or styled <span> takes that style too.
    wrapper = re.fullmatch(r"\s*<(b|strong|i|em|span)\b([^>]*)>(.*)</\1>\s*", inner, re.S)
    if wrapper:
        tag, wrapper_attributes, _ = wrapper.groups()
        if tag in ("b", "strong"):
            style["font-weight"] = "bold"
        elif tag in ("i", "em"):
            style["font-style"] = "italic"
        else:
            span_classes = re.search(r'class="([^"]*)"', wrapper_attributes)
            for name in span_classes.group(1).split() if span_classes else []:
                style.update(rules.get(f".{name}", {}))
                style.update(rules.get(f"span.{name}", {}))
    return style


def table_of_contents(zip_file, names, opf):
    nav = next((n for n in names if n.endswith(("nav.xhtml", "nav.html", "toc.xhtml"))), None)
    if nav and re.search(r'properties="[^"]*nav', opf):
        return [text_of(a).strip() for a in re.findall(r"<a\b[^>]*>(.*?)</a>", read(zip_file, nav), re.S)]
    ncx = next((n for n in names if n.endswith(".ncx")), None)
    if ncx:
        return [text_of(t).strip() for t in re.findall(r"<navLabel>\s*<text>(.*?)</text>", read(zip_file, ncx), re.S)]
    return []


def relative_size(value):
    match = re.fullmatch(r"([\d.]+)(em|rem|%)", value)
    return float(match.group(1)) / (100 if match.group(2) == "%" else 1) if match else None


def margin_em(style, side):
    value = style.get(f"margin-{side}") or (style.get("margin", "").split() or [""])[0]
    match = re.fullmatch(r"([\d.]+)(em|pt|px)", value)
    return float(match.group(1)) / {"em": 1, "pt": 12, "px": 16}[match.group(2)] if match else 0.0


def audit_epub(path):
    try:
        with zipfile.ZipFile(path) as zip_file:
            return audit_contents(zip_file)
    # Damage can surface at any read, not just on opening. RuntimeError is an encrypted entry.
    except (zipfile.BadZipFile, zlib.error, EOFError, RuntimeError, StopIteration, KeyError, OSError):
        return ["broken epub"], {}


def audit_contents(zip_file):
    names = zip_file.namelist()
    opf_name = next(n for n in names if n.endswith(".opf"))
    opf = read(zip_file, opf_name)
    item = r"<(?:\w+:)?item\b[^>]*?"
    manifest = {m.group(1): m.group(2) for m in re.finditer(item + r'id="([^"]+)"[^>]*?href="([^"]+)"', opf)}
    manifest |= {m.group(2): m.group(1) for m in re.finditer(item + r'href="([^"]+)"[^>]*?id="([^"]+)"', opf)}
    base = os.path.dirname(opf_name)
    spine = [
        os.path.normpath(os.path.join(base, html.unescape(manifest[ref])))
        for ref in re.findall(r'<(?:\w+:)?itemref\b[^>]*idref="([^"]+)"', opf)
        if ref in manifest
    ]
    documents = {name: read(zip_file, name) for name in spine if name in names}
    if not documents:
        return ["broken epub"], {}

    rules = css_rules("".join(read(zip_file, n) for n in names if n.endswith(".css")))
    joined = "".join(documents.values())
    converter = next((label for marker, label in [
        ("pdftohtml", "pdf conversion"), ("abbyy", "ABBYY OCR"), ("calibre", "Calibre"), ("sigil", "Sigil"),
        ("adobe indesign", "InDesign")] if marker in opf.lower()), "unknown")
    notes = {
        "converter": converter + (" from Kindle MOBI" if "filepos" in joined else ""),
        "title": " ".join(re.findall(r"<dc:title[^>]*>([^<]*)", opf)),
        "creator": " ".join(re.findall(r"<dc:creator[^>]*>([^<]*)", opf)),
    }

    paragraphs, words_per_file = [], []
    for document in documents.values():
        local = {**rules, **css_rules("".join(re.findall(r"<style[^>]*>(.*?)</style>", document, re.S)))}
        words_per_file.append(len(text_of(document).split()))
        paragraphs += [(paragraph_style(local, a, i), text_of(i), i) for a, i in re.findall(r"<p\b([^>]*)>(.*?)</p>", document, re.S)]
    words = notes["words"] = sum(words_per_file)
    body = [(style, text, inner) for style, text, inner in paragraphs if len(text.split()) >= 8]
    body_words = sum(len(text.split()) for _, text, _ in body) or 1

    def share(predicate):
        return sum(len(text.split()) for style, text, _ in body if predicate(style)) / body_words

    common_size = collections.Counter(relative_size(s.get("font-size", "")) for s, _, _ in body).most_common(1)
    html_size = relative_size(rules.get("body", {}).get("font-size", "")) or 1.0
    # Index entries ("chaos, 12, 45") and text broken around equations end unpunctuated too, so they don't count.
    prose = [text for _, text, inner in body
             if sum(token.strip(",;").isdigit() for token in text.split()) < 3 and "<math" not in inner and "<img" not in inner]
    ends_sentence = re.compile(r"[.!?\"'”’)\]…:;—–-]\s*$")
    split = sum(1 for a, b in zip(prose, prose[1:]) if not ends_sentence.search(a.strip()) and re.match(r"\s*[a-z]", b))
    text = text_of(joined)
    toc = table_of_contents(zip_file, names, opf)
    notes["toc"] = len(toc)
    empty = sum(1 for _, text_, inner in paragraphs if not text_.strip() and "<img" not in inner)
    images = sum(1 for n in names if n.lower().endswith((".jpg", ".jpeg", ".png", ".gif")))
    watermark = re.search(r"z-?lib(rary)?\.|1lib\.|oceanofpdf|ebook-?hunter|libgen\.|epubpub|wowebook|it-ebooks|"
                          r"dokumen\.pub|pdfdrive", text, re.I)

    checks = {
        "bold body text": share(lambda s: s.get("font-weight", "") in ("bold", "bolder", "600", "700", "800", "900")) > 0.3,
        "italic body text": share(lambda s: s.get("font-style") == "italic") > 0.4,
        "centred or right-aligned body text": share(lambda s: s.get("text-align") in ("center", "right")) > 0.3,
        "fixed font size": share(lambda s: re.search(r"\d(px|pt)\b", s.get("font-size", ""))) > 0.5,
        # "small" is about 83%, which reads fine.
        "tiny or huge body font": bool(common_size and common_size[0][0] and not 0.75 <= common_size[0][0] * html_size <= 1.3)
        or share(lambda s: s.get("font-size") in {"xx-small", "x-small", "large", "x-large", "xx-large"}) > 0.5,
        # Spaced and indented at once is a conversion artifact; spaced alone is block layout.
        "blank line between every paragraph": share(lambda s: max(margin_em(s, "top"), margin_em(s, "bottom")) >= 0.9
                                                    and bool(re.match(r"0*\.?0*[1-9]", s.get("text-indent", "0")))) > 0.5,
        "odd line spacing": share(lambda s: bool(re.search(r"\d(px|pt)$", s.get("line-height", ""))
                                                 or re.fullmatch(r"[2-9](\.\d+)?", s.get("line-height", "")))) > 0.5,
        "empty paragraphs used as spacing": bool(paragraphs) and empty / len(paragraphs) > 0.2,
        "line breaks inside paragraphs": bool(body) and sum(inner.count("<br") for _, _, inner in body) / len(body) > 1,
        # OCR and PDF conversions break paragraphs at line or page ends.
        "paragraphs split mid-sentence": bool(prose) and split / len(prose) > 0.08,
        "hyphenation breaks": bool(words) and len(re.findall(r"\b[a-z]{2,}- [a-z]{2,}\b", text)) / words * 10000 > 3,
        "garbled characters": len(re.findall(r"â€|Ã[\x80-\xbf©¨¢]|�", text)) > 20,
        "site watermark in text": bool(watermark),
        "no table of contents": words > 30000 and len(toc) < 3,
        "most of the book in one file": words > 30000 and max(words_per_file) / words > 0.5,
        "scanned images, little text": words < 5000 and images > 20,
        "possibly a sample": words < 5000 and images <= 20,
        "no cover": not re.search(r'properties="[^"]*cover-image|name="cover"', opf),
    }
    return [issue for issue, failed in checks.items() if failed], notes


def audit_pdf(path):
    info = subprocess.run(["pdfinfo", path], capture_output=True, text=True).stdout
    pages = int((re.search(r"Pages:\s+(\d+)", info) or re.match("()", "0")).group(1) or 0)
    sample = subprocess.run(["pdftotext", "-l", "30", path, "-"], capture_output=True, text=True).stdout
    notes = {"converter": "pdf", "pages": pages, "words": len(sample.split()), "title": sample[:3000]}
    return (["pdf without text layer"] if notes["words"] < 30 * min(pages, 30) else []), notes


def audit(path):
    if not os.access(path, os.R_OK):
        return ["unreadable file"], {}
    if path.lower().endswith(".epub"):
        return audit_epub(path)
    if path.lower().endswith(".pdf"):
        return audit_pdf(path)
    return ["format the audit can't read"], {}


def phrase(text):
    return " " + " ".join(re.findall(r"[a-z0-9]+", text.lower().replace("'", "").replace("’", ""))) + " "


def is_other_book(notes, title, author):
    """Neither the requested title nor the author's surname appears in the file's own metadata (or a PDF's first
    pages). One of the two is enough: metadata is often half filled in."""
    short_title = re.split(r"[:(]", title or "")[0]
    surname = (author.split(",")[0] if "," in author else (author.split() or [""])[-1]) if author else ""
    own = phrase(notes.get("title", "") + " " + notes.get("creator", ""))
    return bool(short_title.strip()) and phrase(short_title) not in own and (not surname or phrase(surname) not in own)


def requested_book(task):
    """The book this download was for: Shelfmark passes the release's name ("Hyperion 1 Hyperion 0575099968 b f 281"),
    so the request's own title, author and failed releases come from its database, which links the two."""
    try:
        with sqlite3.connect(f"file:{os.environ['CONFIG_DIR']}/users.db?mode=ro", uri=True) as database:
            row = database.execute(
                "select r.book_data from download_history h join download_requests r on r.id = h.request_id "
                "where h.task_id = ?", (task.get("task_id"),)).fetchone()
    except (KeyError, sqlite3.Error):
        row = None
    book = json.loads(row[0]) if row else {}
    # Without a request (a manual download), the release name minus ISBNs and LibGen's "b f 123" ids.
    fallback = re.sub(r"\b[\dxX]{9,13}\b;?|\bb [fl] \d+$", "", task.get("title") or "").strip()
    return book.get("title") or fallback, book.get("author") or task.get("author") or "", len(book.get("failed_releases") or [])


def log(directory, **entry):
    path = os.path.join(directory, "log.tsv")
    with open(path, "a") as out:
        if out.tell() == 0:
            out.write("\t".join(entry) + "\n")
        out.write("\t".join(str(value).replace("\t", " ").replace("\n", " ") for value in entry.values()) + "\n")


def hook(payload):
    """Shelfmark post-download hook: reject a bad download so Shelfmark moves on to the next release."""
    task = payload.get("task", {})
    if task.get("content_type") == "audiobook":
        return 0
    files = [p for p in payload.get("paths", {}).get("final_paths", []) if os.path.isfile(p)]
    books = [p for p in files if p.lower().endswith((".epub", ".pdf") + UNREADABLE_FORMATS)]
    title, author, tries = requested_book(task)
    results = {path: audit(path) for path in books}
    for path, (issues, notes) in results.items():
        if notes and is_other_book(notes, title, author):
            issues.append("a different book")
    problems = sorted({issue for issues, _ in results.values() for issue in issues if issue in REJECT})
    directory = os.environ.get("EBOOK_AUDIT_DIR", ".")
    settled = bool(problems) and not set(problems) & UNUSABLE and tries >= TRIES_BEFORE_SETTLING
    if settled:
        problems = []
    protocol = "http" if task.get("source") != "prowlarr" else "torrent" if payload.get("transfer", {}).get("is_torrent") else "nzb"
    first_notes = next(iter(results.values()), ([], {}))[1]
    log(directory, time=datetime.datetime.now().isoformat(timespec="seconds"), verdict="rejected" if problems else "settled" if settled else "accepted",
        title=title, author=author, source=task.get("source"), protocol=protocol,
        issues="; ".join(sorted({i for issues, _ in results.values() for i in issues})),
        converter=first_notes.get("converter", ""), words=first_notes.get("words", ""),
        files="; ".join(os.path.basename(p) for p in files))
    if not problems:
        return 0
    rejected = os.path.join(directory, "rejected")
    os.makedirs(rejected, exist_ok=True)
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    for path in files:
        shutil.move(path, os.path.join(rejected, f"{stamp} {os.path.basename(path)}"))
    print(f"rejected by ebook audit: {', '.join(problems)}", file=sys.stderr)
    return 1


def main(arguments):
    payload = sys.stdin.read() if not sys.stdin.isatty() else ""
    if payload.strip().startswith("{"):
        return hook(json.loads(payload))
    paths = [
        os.path.join(root, name)
        for argument in arguments
        for root, _, names in (os.walk(argument) if os.path.isdir(argument) else [(os.path.dirname(argument), None, [os.path.basename(argument)])])
        for name in sorted(names)
        if name.lower().endswith((".epub", ".pdf"))
    ]
    failed = False
    for path in paths:
        issues, notes = audit(path)
        bad = set(issues) & REJECT
        failed |= bool(bad)
        if issues:
            print(f"{'REPLACE' if bad else 'ok     '}  {path}\n         {'; '.join(issues)} ({notes.get('converter', '')}, {notes.get('words', '?')} words)")
    print(f"{len(paths)} files audited", file=sys.stderr)
    return 1 if failed else 0


def damaged_epub():
    """An EPUB whose chapter no longer matches its checksum."""
    epub = io.BytesIO()
    with zipfile.ZipFile(epub, "w") as zip_file:
        zip_file.writestr("content.opf", '<item id="a" href="a.xhtml"/><itemref idref="a"/>')
        zip_file.writestr("a.xhtml", "<p>chapter</p>")
    return io.BytesIO(epub.getvalue().replace(b"chapter", b"chaptex"))


assert audit_epub(damaged_epub()) == (["broken epub"], {})
assert phrase("Zoe's Tale") == " zoes tale "
assert requested_book({"title": "Hyperion 1 Hyperion 0575099968; 9780575099968 b f 2816532", "author": "Dan Simmons"})[0] == "Hyperion 1 Hyperion"
assert is_other_book({"title": "Time's Eye", "creator": "Arthur C. Clarke"}, "Time", "Stephen Baxter")
assert not is_other_book({"title": "Manifold: Time", "creator": "Stephen Baxter"}, "Time", "Stephen Baxter")
assert not is_other_book({"title": "Culture 1", "creator": "Banks, Iain M"}, "Consider Phlebas", "Banks, Iain M.")

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
