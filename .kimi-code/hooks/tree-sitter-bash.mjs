//#region src/node.ts
/**
* Mutable node under construction. The parser builds trees with this class and
* exposes them through the readonly `SyntaxNode` interface; once a node is
* handed out it must be treated as immutable.
*/
var SyntaxNodeBuilder = class {
	type;
	text;
	startIndex;
	endIndex;
	isNamed;
	parent = null;
	children = [];
	namedChildren = [];
	constructor(init) {
		if (init.startIndex < 0 || init.endIndex < init.startIndex || init.endIndex > init.source.length) throw new RangeError(`invalid node range [${init.startIndex}, ${init.endIndex}) for source of length ${init.source.length}`);
		this.type = init.type;
		this.startIndex = init.startIndex;
		this.endIndex = init.endIndex;
		this.isNamed = init.isNamed ?? true;
		this.text = init.source.slice(init.startIndex, init.endIndex);
	}
	/** Attach a child, wiring its parent pointer. Named children are also added
	*  to `namedChildren`. Returns the child for chaining.
	*
	*  Children must lie inside the parent's range and be appended in source
	*  order without overlapping the previous sibling (a zero-width child may
	*  start exactly where the previous sibling ends). */
	addChild(child) {
		if (child.parent !== null) throw new Error(`node '${child.type}' already has a parent`);
		if (child.startIndex < this.startIndex || child.endIndex > this.endIndex) throw new RangeError(`child '${child.type}' [${child.startIndex}, ${child.endIndex}) escapes parent '${this.type}' [${this.startIndex}, ${this.endIndex})`);
		const last = this.children.at(-1);
		if (last !== void 0 && child.startIndex < last.endIndex) throw new RangeError(`child '${child.type}' [${child.startIndex}, ${child.endIndex}) overlaps sibling '${last.type}' [${last.startIndex}, ${last.endIndex})`);
		child.parent = this;
		this.children.push(child);
		if (child.isNamed) this.namedChildren.push(child);
		return child;
	}
};
/** Convenience factory for a detached node. */
function createNode(init) {
	return new SyntaxNodeBuilder(init);
}
/**
* Pre-order traversal of the named descendants of `root` (not including
* `root` itself), filtered to the given types. With no types, returns every
* named descendant in pre-order. Iterative with an explicit stack so that
* pathologically deep trees cannot overflow the call stack.
*/
function descendantsOfType(root, ...types) {
	const wanted = types.length > 0 ? new Set(types) : null;
	const out = [];
	const stack = [];
	for (let i = root.namedChildren.length - 1; i >= 0; i--) stack.push(root.namedChildren[i]);
	while (stack.length > 0) {
		const node = stack.pop();
		if (wanted === null || wanted.has(node.type)) out.push(node);
		for (let i = node.namedChildren.length - 1; i >= 0; i--) stack.push(node.namedChildren[i]);
	}
	return out;
}
//#endregion
//#region src/budget.ts
const DEFAULT_TIMEOUT_MS = 50;
const DEFAULT_MAX_NODES = 5e4;
/** Internal control-flow error. Never escapes the `parse` entry point. */
var Aborted = class extends Error {
	constructor(message) {
		super(message);
		this.name = "Aborted";
	}
};
var ParseBudget = class {
	deadline;
	maxNodes;
	nodeCount = 0;
	constructor(options = {}) {
		const timeoutMs = options.timeoutMs ?? 50;
		this.deadline = Date.now() + timeoutMs;
		this.maxNodes = options.maxNodes ?? 5e4;
	}
	/** Number of nodes created so far. */
	get nodesUsed() {
		return this.nodeCount;
	}
	/**
	* Account for one created node and re-check the deadline. Throws `Aborted`
	* when the node cap is exceeded or the deadline has been reached.
	*/
	tick() {
		this.nodeCount++;
		if (this.nodeCount > this.maxNodes) throw new Aborted(`parse aborted: node budget exceeded (${this.nodeCount} > ${this.maxNodes})`);
		if (Date.now() >= this.deadline) throw new Aborted(`parse aborted: timeout`);
	}
	/**
	* Re-check the deadline WITHOUT counting a node. For long scan loops that
	* run many iterations per produced node (character-level scanning), called
	* at intervals so the deadline is still enforced promptly.
	*/
	progress() {
		if (Date.now() >= this.deadline) throw new Aborted(`parse aborted: timeout`);
	}
};
//#endregion
//#region src/grammar.ts
/** Single-character special parameters: $@ $* $# $? $- $$ $! $0 and $_. */
const SPECIAL_VARIABLES = [
	"@",
	"*",
	"#",
	"?",
	"-",
	"$",
	"!",
	"0",
	"_"
];
/** Special parameter characters that may follow `$` directly, as a string
*  for `includes` checks. Derived from SPECIAL_VARIABLES by dropping `0`
*  and `_`, which are word characters matched by the `\w+` rule instead. */
const SPECIAL_VARIABLE_CHARS = SPECIAL_VARIABLES.filter((ch) => !/\w/.test(ch)).join("");
/** Operators that open a `file_redirect` (heredoc and herestring operators
*  are handled separately). `<>` is included even though tree-sitter-bash
*  0.25.0 fails to parse it — it is a real bash operator (`exec 3<>file`). */
const FILE_REDIRECT_OPERATORS = [
	"<",
	">",
	">>",
	">&",
	"<&",
	"&>",
	"&>>",
	">|",
	"<>",
	">&-",
	"<&-"
];
/** Keywords that open a declaration_command at statement position. */
const DECLARATION_COMMAND_KEYWORDS = [
	"declare",
	"typeset",
	"export",
	"readonly",
	"local"
];
/** Keywords that open an unset_command at statement position. */
const UNSET_COMMAND_KEYWORDS = ["unset", "unsetenv"];
/** Reserved words that may not be used as a function name in the
*  `name() { ...; }` form (they are keywords in command position). */
const RESERVED_WORDS = [
	"if",
	"then",
	"elif",
	"else",
	"fi",
	"while",
	"until",
	"do",
	"done",
	"for",
	"select",
	"in",
	"case",
	"esac",
	"function",
	"{",
	"}",
	"!",
	...DECLARATION_COMMAND_KEYWORDS,
	...UNSET_COMMAND_KEYWORDS
];
/** Infix operators inside arithmetic / test expressions with their
*  tree-sitter-bash precedence level (grammar.js PREC table; higher binds
*  tighter). `test_operator` binaries sit at level 10 (TEST) and are handled
*  separately. Ternary `? :` is level 2, postfix `++`/`--` level 18, prefix
*  `++`/`--` level 17, prefix `!`/`~`/`+`/`-` level 11. */
const EXPRESSION_PRECEDENCE = {
	"+=": 0,
	"-=": 0,
	"*=": 0,
	"/=": 0,
	"%=": 0,
	"**=": 0,
	"<<=": 0,
	">>=": 0,
	"&=": 0,
	"^=": 0,
	"|=": 0,
	"=": 1,
	"=~": 1,
	"||": 3,
	"&&": 4,
	"|": 5,
	"^": 6,
	"&": 7,
	"==": 8,
	"!=": 8,
	"<": 9,
	"<=": 9,
	">": 9,
	">=": 9,
	"<<": 12,
	">>": 12,
	"+": 13,
	"-": 13,
	"*": 14,
	"/": 14,
	"%": 14,
	"**": 15
};
/** All operator texts the expression lexer recognizes, longest first so
*  matching is greedy (`**=` before `**` before `*`). `;` and `,` only act
*  as separators (c-style for headers and comma lists), not as operators. */
const EXPRESSION_OPERATORS = [
	"**=",
	"<<=",
	">>=",
	"++",
	"--",
	"**",
	"<<",
	">>",
	"<=",
	">=",
	"==",
	"!=",
	"&&",
	"||",
	"+=",
	"-=",
	"*=",
	"/=",
	"%=",
	"&=",
	"^=",
	"|=",
	"=~",
	"=",
	"+",
	"-",
	"*",
	"/",
	"%",
	"^",
	"&",
	"|",
	"<",
	">",
	"!",
	"~",
	"?",
	":",
	",",
	";"
];
//#endregion
//#region src/lexer.ts
/** How often long scan loops tick the budget, in scanned characters. */
const SCAN_TICK_INTERVAL$1 = 2048;
/**
* Depth cap for the scanBalanced ↔ skipDoubleQuoted mutual recursion
* (`${a#"${a#"…` nests two scan frames per level). Beyond the cap the scan
* reports "unbalanced", letting the parser degrade the construct with
* hasError instead of overflowing the call stack. Sized above the parser's
* own nesting guards (which trigger first for parser-driven recursion);
* this cap only protects lexer-driven scans of pathological input.
*/
const MAX_SCAN_DEPTH = 1024;
const CONTROL_OPERATORS = [
	"&>>",
	"&>",
	"&&",
	"&",
	"|&",
	"||",
	"|",
	";;&",
	";;",
	";&",
	";",
	"(",
	")"
];
const REDIRECT_OPERATORS = [
	"<<-",
	"<<<",
	"<<",
	"<&-",
	"<&",
	"<>",
	"<",
	">&-",
	">&",
	">>",
	">|",
	">"
];
function isWordChar(ch) {
	return ch !== void 0 && /[\w]/.test(ch);
}
function isBlank(ch) {
	return ch === " " || ch === "	" || ch === "\r";
}
function isDigitAt(source, i) {
	const ch = source[i];
	return ch >= "0" && ch <= "9";
}
/** Skip a "..." quoted region starting at `i` (which points at the opening
*  quote). Returns the index just past the closing quote, or `end` when the
*  string is unterminated. Substitution-aware: $(...), ${...} and `...`
*  inside the string may themselves contain quotes. `depth` tracks the
*  scanBalanced ↔ skipDoubleQuoted recursion (see MAX_SCAN_DEPTH). */
function skipDoubleQuoted(source, budget, i, end, depth = 0) {
	if (depth >= MAX_SCAN_DEPTH) return end;
	let j = i + 1;
	let sinceTick = 0;
	while (j < end) {
		if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
			budget.progress();
			sinceTick = 0;
		}
		const ch = source[j];
		if (ch === "\\") {
			j += 2;
			continue;
		}
		if (ch === "\"") return j + 1;
		if (ch === "`") {
			j = skipBacktick(source, budget, j, end);
			continue;
		}
		if (ch === "$") {
			const next = source[j + 1];
			if (next === "(") {
				j = scanBalancedStatements(source, budget, j + 1, end, depth + 1).end;
				continue;
			}
			if (next === "{") {
				j = scanBalanced(source, budget, j + 1, end, "{", "}", depth + 1).end;
				continue;
			}
		}
		j++;
	}
	return end;
}
/** Skip a '...' region starting at `i`. No escapes exist in raw strings. */
function skipSingleQuoted(source, _budget, i, end) {
	const close = source.indexOf("'", i + 1);
	if (close === -1 || close >= end) return end;
	return close + 1;
}
/** Skip a `...` region starting at `i`; \` is an escaped backtick. */
function skipBacktick(source, budget, i, end) {
	let j = i + 1;
	let sinceTick = 0;
	while (j < end) {
		if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
			budget.progress();
			sinceTick = 0;
		}
		const ch = source[j];
		if (ch === "\\") {
			j += 2;
			continue;
		}
		if (ch === "`") return j + 1;
		j++;
	}
	return end;
}
/** Scan a balanced open/close region starting at `i` (which points at the
*  opening character). Quote- and escape-aware. `depth` tracks the
*  scanBalanced ↔ skipDoubleQuoted recursion (see MAX_SCAN_DEPTH). */
function scanBalanced(source, budget, i, end, open, close, depth = 0) {
	if (depth >= MAX_SCAN_DEPTH) return {
		end,
		balanced: false
	};
	let nesting = 0;
	let j = i;
	let sinceTick = 0;
	while (j < end) {
		if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
			budget.progress();
			sinceTick = 0;
		}
		const ch = source[j];
		if (ch === "\\") {
			j += 2;
			continue;
		}
		if (ch === open) nesting++;
		else if (ch === close) {
			nesting--;
			if (nesting === 0) return {
				end: j + 1,
				balanced: true
			};
		} else if (ch === "\"") {
			j = skipDoubleQuoted(source, budget, j, end, depth + 1);
			continue;
		} else if (ch === "'") {
			j = skipSingleQuoted(source, budget, j, end);
			continue;
		} else if (ch === "`") {
			j = skipBacktick(source, budget, j, end);
			continue;
		}
		j++;
	}
	return {
		end,
		balanced: false
	};
}
/** Words after which a `case` word opens a case_statement (statement
*  position) rather than being an ordinary argument. */
const CASE_ENABLING_WORDS = new Set([
	"if",
	"then",
	"elif",
	"else",
	"while",
	"until",
	"do"
]);
/**
* Case-aware variant of scanBalanced for `(` … `)` regions that may hold
* full statements (command/process substitution bodies). A naive paren
* count closes the region early on a case_item pattern (`a) 1;; esac`):
* every item's `)` would decrement the depth. While a `case` is open (seen
* in statement position, not yet closed by `esac`), a `)` at the paren
* depth where the `case` started is a pattern close and does NOT count;
* parens from other constructs inside the case (subshells, $(…), the
* optional `(` of an item) balance themselves normally.
*
* Statement position is approximated lexically: `case` counts as a keyword
* after `(`, `;`, `&`, `|`, a newline, `{`, or one of the compound
* keywords in CASE_ENABLING_WORDS — so `echo case` does not confuse the
* scan. `esac` pops the innermost open case regardless of position (the
* reference scanner emits the esac token even in argument position).
*
* Heredoc-aware: a `<<` / `<<-` operator queues its delimiter word, and the
* body lines of every pending heredoc are skipped wholesale right after
* the next newline — quotes, parens and substitutions inside a heredoc
* body must not affect the paren count. `((` opens an arithmetic region,
* skipped as one balanced unit so a left-shift `<<` is not mistaken for a
* heredoc operator. Comments (`#` at the start of a word, judged by the
* preceding character after looking through `\`+newline continuations)
* are skipped to end of line, `${ ... }` / `$[ ... ]` expansions,
* word-glued `[ ... ]` subscripts, and `[[ ... ]]` conditional regions
* are skipped as balanced units, so a `<<` inside any of these
* non-redirection contexts is likewise not mistaken for a heredoc
* operator.
*/
function scanBalancedStatements(source, budget, i, end, depth = 0) {
	if (depth >= MAX_SCAN_DEPTH) return {
		end,
		balanced: false
	};
	let nesting = 0;
	/** Paren depths at which each open case_statement started. */
	const caseDepths = [];
	/** Heredoc delimiters queued since the last newline. */
	const pendingHeredocs = [];
	let j = i;
	/** What preceded the current position: 'start' | 'sep' | 'keyword' | 'word'. */
	let previous = "start";
	let sinceTick = 0;
	while (j < end) {
		if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
			budget.progress();
			sinceTick = 0;
		}
		const ch = source[j];
		if (ch === "\\") {
			j += 2;
			continue;
		}
		if (ch === "\"") {
			j = skipDoubleQuoted(source, budget, j, end, depth + 1);
			previous = "word";
			continue;
		}
		if (ch === "'") {
			j = skipSingleQuoted(source, budget, j, end);
			previous = "word";
			continue;
		}
		if (ch === "`") {
			j = skipBacktick(source, budget, j, end);
			previous = "word";
			continue;
		}
		if (ch === " " || ch === "	" || ch === "\r") {
			j++;
			continue;
		}
		if (ch === "\n") {
			j++;
			if (pendingHeredocs.length > 0) {
				j = skipHeredocBodies(source, budget, j, end, pendingHeredocs);
				pendingHeredocs.length = 0;
			}
			previous = "sep";
			continue;
		}
		if (ch === ";" || ch === "&" || ch === "|") {
			previous = "sep";
			j++;
			continue;
		}
		if (ch === "{") {
			previous = "sep";
			j++;
			continue;
		}
		if (ch === "#") {
			let p = j - 1;
			while (p - 1 >= i && source[p] === "\n" && source[p - 1] === "\\") p -= 2;
			const prev = p >= i ? source[p] : void 0;
			if (prev === void 0 || isBlank(prev) || prev === "\n" || prev === ";" || prev === "&" || prev === "|" || prev === "(") {
				while (j < end && source[j] !== "\n") j++;
				continue;
			}
		}
		if (ch === "$" && (source[j + 1] === "{" || source[j + 1] === "[")) {
			const open = source[j + 1];
			j = scanBalanced(source, budget, j + 1, end, open, open === "{" ? "}" : "]", depth + 1).end;
			previous = "word";
			continue;
		}
		if (ch === "[" && source[j + 1] === "[" && previous !== "word") {
			j = scanBalanced(source, budget, j, end, "[", "]", depth + 1).end;
			previous = "word";
			continue;
		}
		if (ch === "[" && j > i && isWordChar(source[j - 1])) {
			j = scanBalanced(source, budget, j, end, "[", "]", depth + 1).end;
			previous = "word";
			continue;
		}
		if (ch === "<") {
			const heredoc = scanHeredocDelimiter(source, budget, j, end, depth);
			if (heredoc !== null) {
				pendingHeredocs.push(heredoc);
				j = heredoc.end;
			} else j++;
			previous = "word";
			continue;
		}
		if (ch === "(") {
			if (source[j + 1] === "(") {
				const arith = scanBalanced(source, budget, j, end, "(", ")", depth + 1);
				if (j === i) return {
					end: arith.end,
					balanced: arith.balanced
				};
				j = arith.end;
				previous = "word";
				continue;
			}
			nesting++;
			previous = "sep";
			j++;
			continue;
		}
		if (ch === ")") {
			if (caseDepths.length > 0 && caseDepths.at(-1) === nesting) {
				previous = "sep";
				j++;
				continue;
			}
			nesting--;
			if (nesting === 0) return {
				end: j + 1,
				balanced: true
			};
			previous = "word";
			j++;
			continue;
		}
		let k = j;
		while (k < end && isWordChar(source[k])) k++;
		if (k > j) {
			const word = source.slice(j, k);
			if (word === "esac" && caseDepths.length > 0) {
				caseDepths.pop();
				previous = "sep";
			} else if (word === "case" && previous !== "word") {
				caseDepths.push(nesting);
				previous = "word";
			} else previous = CASE_ENABLING_WORDS.has(word) ? "keyword" : "word";
			j = k;
			continue;
		}
		previous = "word";
		j++;
	}
	return {
		end,
		balanced: false
	};
}
/** Parse a heredoc operator (`<<` / `<<-`) and its delimiter word, starting
*  at `i` (which points at the first `<`). Returns the delimiter with quotes
*  and backslashes removed (mirroring the parser's extractHeredocSpec),
*  whether `<<-` strips leading tabs, and the index just past the delimiter
*  word — or null when this `<` does not open a heredoc with a non-empty
*  delimiter (`<<<` herestring, another redirect, or malformed input).
*  Substitution syntax inside the delimiter word (`$( )`, `${ }`, `$[ ]`,
*  backticks) is scanned wholesale as part of the word. */
function scanHeredocDelimiter(source, budget, i, end, depth) {
	if (source[i + 1] !== "<") return null;
	let j = i + 2;
	if (source[j] === "<") return null;
	let stripTabs = false;
	if (source[j] === "-") {
		stripTabs = true;
		j++;
	}
	while (j < end && (source[j] === " " || source[j] === "	" || source[j] === "\r")) j++;
	let raw = "";
	while (j < end) {
		const ch = source[j];
		if (ch === " " || ch === "	" || ch === "\r" || ch === "\n") break;
		if (ch === "&" || ch === "|" || ch === ";" || ch === "(" || ch === ")" || ch === "<" || ch === ">") break;
		if (ch === "$" && (source[j + 1] === "(" || source[j + 1] === "{" || source[j + 1] === "[")) {
			const open = source[j + 1];
			const region = open === "(" ? scanBalancedStatements(source, budget, j + 1, end, depth + 1) : scanBalanced(source, budget, j + 1, end, open, open === "{" ? "}" : "]", depth + 1);
			if (!region.balanced) return null;
			raw += source.slice(j, region.end);
			j = region.end;
			continue;
		}
		if (ch === "`") {
			const backtickEnd = skipBacktick(source, budget, j, end);
			if (backtickEnd >= end) return null;
			raw += source.slice(j, backtickEnd);
			j = backtickEnd;
			continue;
		}
		if (ch === "\\") {
			if (j + 1 >= end || source[j + 1] === "\n") return null;
			raw += ch + source[j + 1];
			j += 2;
			continue;
		}
		if (ch === "'") {
			const close = source.indexOf("'", j + 1);
			if (close === -1 || close >= end) return null;
			raw += source.slice(j, close + 1);
			j = close + 1;
			continue;
		}
		if (ch === "\"") {
			let k = j + 1;
			for (;;) {
				if (k >= end) return null;
				if (source[k] === "\\") {
					k += 2;
					continue;
				}
				if (source[k] === "\"") break;
				k++;
			}
			raw += source.slice(j, k + 1);
			j = k + 1;
			continue;
		}
		raw += ch;
		j++;
	}
	let delimiter = "";
	for (let k = 0; k < raw.length; k++) {
		const ch = raw[k];
		if (ch === "\\" && k + 1 < raw.length) {
			delimiter += raw[k + 1];
			k++;
		} else if (ch !== "\"" && ch !== "'") delimiter += ch;
	}
	if (delimiter.length === 0) return null;
	return {
		delimiter,
		stripTabs,
		end: j
	};
}
/** Skip the body lines of each queued heredoc, starting at `i` (just past
*  the newline that ended the command line). Bodies are consumed in queue
*  order, each up to its delimiter line (`<<-` allows leading tabs before
*  the marker), mirroring readHeredocBody; a delimiter directly followed
*  by `)` also closes the body — the paren belongs to the enclosing
*  substitution and is left for the paren scan. A body whose delimiter
*  never appears swallows the rest of the range. */
function skipHeredocBodies(source, budget, i, end, specs) {
	let j = i;
	for (const spec of specs) {
		let lineStart = j;
		let closed = false;
		while (lineStart < end) {
			budget.progress();
			let marker = lineStart;
			if (spec.stripTabs) while (marker < end && source[marker] === "	") marker++;
			if (source.startsWith(spec.delimiter, marker)) {
				const after = marker + spec.delimiter.length;
				if (after >= end) {
					j = end;
					closed = true;
					break;
				}
				if (source[after] === "\n") {
					j = after + 1;
					closed = true;
					break;
				}
				if (source[after] === ")") {
					j = after;
					closed = true;
					break;
				}
			}
			const newline = source.indexOf("\n", lineStart);
			if (newline === -1 || newline >= end) break;
			lineStart = newline + 1;
		}
		if (!closed) return end;
	}
	return j;
}
/** Skip a $-construct starting at `i` (which points at the `$`). Handles
*  $(...), $((...)), ${...}, $'...' (escape-aware: \' does not close),
*  $name and the single-character specials. A `$` followed by anything else
*  (including a double quote) consumes just the `$`. */
function skipDollar(source, budget, i, end) {
	const next = source[i + 1];
	if (next === "(") return scanBalancedStatements(source, budget, i + 1, end).end;
	if (next === "{") return scanBalanced(source, budget, i + 1, end, "{", "}").end;
	if (next === "[") return scanBalanced(source, budget, i + 1, end, "[", "]").end;
	if (next === "'") {
		let j = i + 2;
		let sinceTick = 0;
		while (j < end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
				budget.progress();
				sinceTick = 0;
			}
			const ch = source[j];
			if (ch === "\\") {
				j += 2;
				continue;
			}
			if (ch === "'") return j + 1;
			j++;
		}
		return end;
	}
	if (isWordChar(next)) {
		let j = i + 1;
		while (j < end && isWordChar(source[j])) j++;
		return j;
	}
	if (next !== void 0 && SPECIAL_VARIABLE_CHARS.includes(next)) return i + 2;
	return i + 1;
}
var Lexer = class {
	source;
	budget;
	end;
	/** Current scan position; exposed for the parser's heredoc bookkeeping. */
	pos;
	lookahead = [];
	pendingHeredocs = [];
	constructor(source, budget, start = 0, end = source.length) {
		this.source = source;
		this.budget = budget;
		this.end = end;
		this.pos = start;
	}
	/** End of the lexer's range (exclusive). */
	get rangeEnd() {
		return this.end;
	}
	/** Queue a heredoc body to be scanned after the current line. */
	queueHeredoc(spec) {
		this.pendingHeredocs.push(spec);
	}
	peek() {
		return this.peekAt(0);
	}
	/** Look `n` tokens ahead (0 = the next token). Tokens are scanned
	*  on demand and buffered, so lookahead never re-scans. */
	peekAt(n) {
		while (this.lookahead.length <= n) this.lookahead.push(this.scanToken());
		return this.lookahead[n];
	}
	next() {
		if (this.lookahead.length > 0) return this.lookahead.shift();
		return this.scanToken();
	}
	/** Rewind the stream to `pos`, discarding buffered lookahead. Used when
	*  the parser consumed a region character-wise (test commands). */
	reposition(pos) {
		this.pos = pos;
		this.lookahead = [];
	}
	text(token) {
		return this.source.slice(token.start, token.end);
	}
	scanToken() {
		this.budget.progress();
		this.skipBlanks();
		const start = this.pos;
		if (this.pos >= this.end) return this.scanBoundary("eof", start, start);
		const ch = this.source[this.pos];
		if (ch === "\n") {
			this.pos++;
			return this.scanBoundary("newline", start, this.pos);
		}
		if (ch === "#") {
			let sinceTick = 0;
			while (this.pos < this.end && this.source[this.pos] !== "\n") {
				if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
					this.budget.progress();
					sinceTick = 0;
				}
				this.pos++;
			}
			return {
				type: "comment",
				start,
				end: this.pos,
				heredocBodies: []
			};
		}
		if (ch === "<" || ch === ">") {
			if (this.source[this.pos + 1] === "(") return this.scanWord();
			return this.scanOp(REDIRECT_OPERATORS);
		}
		if (ch === "&" || ch === "|" || ch === ";" || ch === "(" || ch === ")") {
			if (ch === "(" && this.source[this.pos + 1] === "(") return this.scanWord();
			return this.scanOp(CONTROL_OPERATORS);
		}
		if (ch === "{" || ch === "}" || ch === "[" || ch === "]") {
			this.pos++;
			return {
				type: "word",
				start,
				end: this.pos,
				heredocBodies: []
			};
		}
		if (ch >= "0" && ch <= "9") {
			let i = this.pos;
			while (i < this.end && isDigitAt(this.source, i)) i++;
			const next = this.source[i];
			if (next === "<" || next === ">") {
				this.pos = i;
				return {
					type: "io_number",
					start,
					end: i,
					heredocBodies: []
				};
			}
			return this.scanWord();
		}
		return this.scanWord();
	}
	/** Produce a newline/eof token, scanning any queued heredoc bodies that
	*  start right after it. */
	scanBoundary(type, start, end) {
		const bodies = [];
		while (this.pendingHeredocs.length > 0) bodies.push(this.readHeredocBody(this.pendingHeredocs.shift()));
		return {
			type,
			start,
			end,
			heredocBodies: bodies
		};
	}
	skipBlanks() {
		let sinceTick = 0;
		for (;;) {
			if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[this.pos];
			if (isBlank(ch)) {
				this.pos++;
				continue;
			}
			if (ch === "\\" && this.source[this.pos + 1] === "\n") {
				this.pos += 2;
				continue;
			}
			return;
		}
	}
	scanOp(table) {
		const start = this.pos;
		for (const op of table) if (this.source.startsWith(op, this.pos) && this.pos + op.length <= this.end) {
			this.pos += op.length;
			return {
				type: "op",
				start,
				end: this.pos,
				heredocBodies: []
			};
		}
		this.pos++;
		return {
			type: "op",
			start,
			end: this.pos,
			heredocBodies: []
		};
	}
	scanWord() {
		const start = this.pos;
		if (this.source[start] === "(" && this.source[start + 1] === "(") {
			this.pos = scanBalanced(this.source, this.budget, start, this.end, "(", ")").end;
			return {
				type: "word",
				start,
				end: this.pos,
				heredocBodies: []
			};
		}
		let i = this.pos;
		let sinceTick = 0;
		while (i < this.end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL$1) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[i];
			if (isBlank(ch) || ch === "\n") break;
			if (ch === "&" || ch === "|" || ch === ";" || ch === "(" || ch === ")") break;
			if (ch === "{" || ch === "}" || ch === "[" || ch === "]") break;
			if (ch === "<" || ch === ">") {
				if (this.source[i + 1] === "(") {
					i = scanBalancedStatements(this.source, this.budget, i + 1, this.end).end;
					continue;
				}
				break;
			}
			if (ch === "\\") {
				if (this.source[i + 1] === "\n") break;
				i += 2;
				continue;
			}
			if (ch === "\"") {
				i = skipDoubleQuoted(this.source, this.budget, i, this.end);
				continue;
			}
			if (ch === "'") {
				i = skipSingleQuoted(this.source, this.budget, i, this.end);
				continue;
			}
			if (ch === "`") {
				i = skipBacktick(this.source, this.budget, i, this.end);
				continue;
			}
			if (ch === "$") {
				i = skipDollar(this.source, this.budget, i, this.end);
				continue;
			}
			i++;
		}
		if (i === start) i++;
		this.pos = i;
		return {
			type: "word",
			start,
			end: i,
			heredocBodies: []
		};
	}
	/**
	* Scan one heredoc body, starting at the current position (right after the
	* newline that ended the command line). Matches tree-sitter-bash's layout:
	* for `<<-` only the first body line's leading tabs are stripped; the end
	* marker is the bare delimiter word and any tabs before it belong to the
	* body.
	*/
	readHeredocBody(spec) {
		let bodyStart = this.pos;
		if (spec.stripTabs) while (bodyStart < this.end && this.source[bodyStart] === "	") bodyStart++;
		let lineStart = this.pos;
		while (lineStart < this.end) {
			this.budget.progress();
			let marker = lineStart;
			if (spec.stripTabs) while (marker < this.end && this.source[marker] === "	") marker++;
			if (spec.delimiter.length > 0 && this.source.startsWith(spec.delimiter, marker)) {
				const after = marker + spec.delimiter.length;
				if (after >= this.end || this.source[after] === "\n") {
					this.pos = after;
					return {
						bodyStart,
						bodyEnd: marker,
						endStart: marker,
						endEnd: after,
						found: true
					};
				}
			}
			const newline = this.source.indexOf("\n", lineStart);
			if (newline === -1) break;
			lineStart = newline + 1;
		}
		this.pos = this.end;
		return {
			bodyStart,
			bodyEnd: this.end,
			endStart: this.end,
			endEnd: this.end,
			found: false
		};
	}
};
const FILE_REDIRECT_OP_SET = new Set(FILE_REDIRECT_OPERATORS);
const DECLARATION_COMMAND_SET = new Set(DECLARATION_COMMAND_KEYWORDS);
const UNSET_COMMAND_SET = new Set(UNSET_COMMAND_KEYWORDS);
const RESERVED_WORD_SET = new Set(RESERVED_WORDS);
const NUMBER_RE = /^-?(0x)?[0-9]+(#[0-9A-Za-z@_]+)?$/;
const ASSIGNMENT_RE = /^[A-Za-z_][A-Za-z0-9_]*\+?=/;
const ASSIGNMENT_SPLIT_RE = /^([A-Za-z_][A-Za-z0-9_]*)(\+?=)/;
const SUBSCRIPT_ASSIGNMENT_RE = /^(\w+)\[([^\]\n]*)\](\+?=)/;
const IDENTIFIER_RE = /^[A-Za-z_]\w*$/;
/** Function names additionally allow `:` (`foo::bar() { … }` — the
*  reference accepts any such word as a function name). */
const FUNCTION_NAME_RE = /^[A-Za-z_][\w:]*$/;
const BRACE_EXPRESSION_RE = /^\{(\d+)\.\.(\d+)\}/;
/** Statement-position `((…))` that tree-sitter-bash parses as a
*  test_command: inner text starting with an identifier-ish token
*  (letters/digits/`_`/`-`) ending in `++`/`--`. */
const PAREN_TEST_RE = /^\(\(\s*[A-Za-z_][\w-]*(\+\+|--)/;
const STOP_THEN = new Set(["then"]);
const STOP_DO = new Set(["do"]);
const STOP_DONE = new Set(["done"]);
const STOP_IF_BODY = new Set([
	"elif",
	"else",
	"fi"
]);
const STOP_FI = new Set(["fi"]);
const STOP_CLOSE_BRACE = new Set(["}"]);
const STOP_ESAC = new Set(["esac"]);
const CASE_TERMINATION_OPS = new Set([
	";;",
	";&",
	";;&"
]);
/** How often long scan loops tick the budget, in scanned characters. */
const SCAN_TICK_INTERVAL = 2048;
const PREC_TERNARY = 2;
const PREC_TEST = 10;
const PREC_UNARY = 11;
const PREC_PREFIX = 17;
const PREC_POSTFIX = 18;
function isFileRedirectOp(text) {
	return FILE_REDIRECT_OP_SET.has(text);
}
/** Strip quoting from a heredoc delimiter word; any quote or backslash in
*  the raw text marks the body as quoted (no expansions). */
function extractHeredocSpec(raw, stripTabs) {
	let delimiter = "";
	let quoted = false;
	for (let i = 0; i < raw.length; i++) {
		const ch = raw[i];
		if (ch === "\\" && i + 1 < raw.length) {
			delimiter += raw[i + 1];
			quoted = true;
			i++;
		} else if (ch === "\"" || ch === "'") quoted = true;
		else delimiter += ch;
	}
	return {
		delimiter,
		stripTabs,
		quoted
	};
}
var Parser = class Parser {
	source;
	budget;
	depth;
	/** Set when any recovery path was taken. */
	hasError = false;
	lexer;
	heredocQueue = [];
	scopeDepth = 0;
	/** Recursion depth of parseLiteral ↔ parseString / parseExpansion (the
	*  ${} nesting chain that stays inside this Parser instance). */
	literalDepth = 0;
	/** Nesting of parenthesized_expression inside the expression parser. */
	exprDepth = 0;
	/** True while parsing inside a heredoc's line tail: a second heredoc
	*  cannot be represented and degrades to ERROR (see parseHeredocRedirect). */
	noHeredoc = false;
	/** Nesting of case_item statement lists (see parseCaseItemStatements). */
	caseItemDepth = 0;
	/** End of the most recently consumed `;`/`&`/`;;`/newline terminator in
	*  any statement list. case_item uses it to extend its range over a
	*  trailing terminator before `esac`, matching the reference (whose
	*  last_case_item includes the final _terminator in its range). */
	lastTerminatorEnd = 0;
	constructor(source, budget, depth = 0) {
		this.source = source;
		this.budget = budget;
		this.depth = depth;
	}
	frame(type, start, end, children = [], isNamed = true) {
		this.budget.tick();
		const frame = {
			type,
			start,
			end,
			isNamed,
			parent: null,
			children
		};
		for (const child of children) child.parent = frame;
		return frame;
	}
	anon(type, start, end) {
		return this.frame(type, start, end, [], false);
	}
	addKid(parent, child) {
		child.parent = parent;
		parent.children.push(child);
	}
	text(start, end) {
		return this.source.slice(start, end);
	}
	tokenText(token) {
		return this.source.slice(token.start, token.end);
	}
	endOf(kids, fallback) {
		return kids.length > 0 ? kids.at(-1).end : fallback;
	}
	isStatementStart(token) {
		if (token.type === "word" || token.type === "io_number") return true;
		if (token.type !== "op") return false;
		const text = this.tokenText(token);
		return text === "(" || text === "<<<" || text === "<<" || text === "<<-" || isFileRedirectOp(text);
	}
	/** Peeked word token whose text equals `keyword`. */
	peekKeyword(keyword) {
		const token = this.lexer.peek();
		return token.type === "word" && this.tokenText(token) === keyword;
	}
	/** Consume a keyword as an anonymous child; false (no consume) when the
	*  next token is not that keyword. */
	consumeKeyword(kids, keyword) {
		if (!this.peekKeyword(keyword)) return false;
		const token = this.lexer.next();
		kids.push(this.anon(keyword, token.start, token.end));
		return true;
	}
	/** program: the whole source as one statement list. */
	parseProgram() {
		this.lexer = new Lexer(this.source, this.budget, 0, this.source.length);
		const children = this.parseStatementList();
		return this.frame("program", 0, this.source.length, children);
	}
	/** Parse a sub-range as a statement list (body of $( … ), ` … `, <( … )).
	*  The sub-parser chain is the deepest per-level recursion in the
	*  parser, so it has its own, tighter cap — see MAX_SUBSTITUTION_DEPTH. */
	parseScopedStatements(start, end) {
		if (this.depth + 1 >= 150) {
			this.hasError = true;
			return [this.frame("ERROR", start, end)];
		}
		const sub = new Parser(this.source, this.budget, this.depth + 1);
		sub.lexer = new Lexer(this.source, this.budget, start, end);
		const children = sub.parseStatementList();
		if (sub.hasError) this.hasError = true;
		return children;
	}
	/**
	* _statements: statements separated/terminated by ; & and newlines.
	* `;`/`&`/`;;` terminators become anonymous children; newlines and
	* comments do not (comments stay named children) — tree-sitter-bash never
	* emits `\n` terminator nodes either. Parsing stops (without consuming)
	* at a word in stopWords (then/do/done/fi/esac/…), an op in stopOps
	* (case_item terminators), or a `)` when stopAtParen is set.
	*/
	parseStatementList(options = {}) {
		const children = [];
		let needTerminator = false;
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "eof") {
				this.completeHeredocs(token.heredocBodies);
				this.failOpenHeredocs();
				break;
			}
			if (token.type === "newline") {
				this.lexer.next();
				this.completeHeredocs(token.heredocBodies);
				this.lastTerminatorEnd = token.end;
				needTerminator = false;
				continue;
			}
			if (token.type === "comment") {
				this.lexer.next();
				children.push(this.frame("comment", token.start, token.end));
				continue;
			}
			if (token.type === "word" && options.stopWords?.has(this.tokenText(token)) === true) {
				if (needTerminator && options.terminatorRequired === true) this.hasError = true;
				break;
			}
			const op = token.type === "op" ? this.tokenText(token) : "";
			if (token.type === "op" && options.stopOps?.has(op) === true) break;
			if (token.type === "op" && op === ")" && options.stopAtParen === true) {
				this.failOpenHeredocs();
				break;
			}
			if (token.type === "op" && (op === ";" || op === "&" || op === ";;")) {
				this.lexer.next();
				children.push(this.anon(op, token.start, token.end));
				this.lastTerminatorEnd = token.end;
				needTerminator = false;
				continue;
			}
			if (token.type === "op" && (op === ")" || op === "&&" || op === "||" || op === "|" || op === "|&" || op === ";&" || op === ";;&")) {
				this.hasError = true;
				this.lexer.next();
				children.push(this.frame("ERROR", token.start, token.end, [this.anon(op, token.start, token.end)]));
				needTerminator = false;
				continue;
			}
			if (needTerminator) this.hasError = true;
			children.push(this.parseList());
			needTerminator = true;
		}
		return children;
	}
	/** Consume newlines and comments in operator-continuation position
	*  (`a &&\n b`). Returns the comment nodes; newlines are dropped. */
	skipContinuation() {
		const comments = [];
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "newline") {
				this.lexer.next();
				this.completeHeredocs(token.heredocBodies);
				continue;
			}
			if (token.type === "comment") {
				this.lexer.next();
				comments.push(this.frame("comment", token.start, token.end));
				continue;
			}
			return comments;
		}
	}
	/** list: statement ((&& | ||) statement)* — left associative. */
	parseList() {
		let left = this.parsePipeline();
		for (;;) {
			const token = this.lexer.peek();
			if (token.type !== "op") break;
			const op = this.tokenText(token);
			if (op !== "&&" && op !== "||") break;
			this.lexer.next();
			const extras = this.skipContinuation();
			if (this.isStatementStart(this.lexer.peek())) {
				const right = this.parsePipeline();
				left = this.frame("list", left.start, right.end, [
					left,
					this.anon(op, token.start, token.end),
					...extras,
					right
				]);
			} else {
				this.hasError = true;
				left = this.frame("list", left.start, token.end, [left, this.anon(op, token.start, token.end)]);
				break;
			}
		}
		return left;
	}
	/** pipeline: statement ((&#124; | &#124;&) statement)* */
	parsePipeline() {
		return this.parsePipelineTail(this.parseStatementNotPipeline());
	}
	parsePipelineTail(first) {
		const kids = [first];
		let end = first.end;
		let pipes = 0;
		for (;;) {
			const token = this.lexer.peek();
			if (token.type !== "op") break;
			const op = this.tokenText(token);
			if (op !== "|" && op !== "|&") break;
			this.lexer.next();
			pipes++;
			kids.push(this.anon(op, token.start, token.end));
			end = token.end;
			kids.push(...this.skipContinuation());
			if (this.isStatementStart(this.lexer.peek())) {
				const next = this.parseStatementNotPipeline();
				kids.push(next);
				end = next.end;
			} else {
				this.hasError = true;
				break;
			}
		}
		if (pipes === 0) return first;
		return this.frame("pipeline", first.start, end, kids);
	}
	/** _statement_not_pipeline: any statement form plus trailing redirects. */
	parseStatementNotPipeline() {
		let inner = this.parseStatementCore();
		const trailing = [];
		for (;;) {
			const next = this.lexer.peek();
			if (next.type === "io_number") {
				trailing.push(this.parseRedirect());
				continue;
			}
			if (next.type === "op") {
				const op = this.tokenText(next);
				if (isFileRedirectOp(op) || op === "<<<" || op === "<<" || op === "<<-") {
					trailing.push(this.parseRedirect());
					continue;
				}
			}
			break;
		}
		if (trailing.length > 0) {
			const kids = inner === null ? trailing : [inner, ...trailing];
			inner = this.frame("redirected_statement", kids[0].start, kids.at(-1).end, kids);
		}
		if (inner === null) {
			this.hasError = true;
			const skipped = this.lexer.next();
			inner = this.frame("ERROR", skipped.start, skipped.end);
		}
		return inner;
	}
	/**
	* Dispatch one statement (no pipeline, no trailing redirects) on its
	* leading token: subshell, negation, compound commands, test commands,
	* declaration/unset commands, function definitions, or a plain command.
	* Reserved words only count at statement position — `echo if` keeps `if`
	* as a word, and a prefix assignment (`x=1 if …`) disables the keyword
	* reading just like in the reference.
	*/
	parseStatementCore() {
		const token = this.lexer.peek();
		if (token.type === "op" && this.tokenText(token) === "(") return this.parseSubshell();
		if (token.type === "word") {
			const text = this.tokenText(token);
			if (text === "!") return this.parseNegatedCommand();
			if (text === "{") {
				if (!BRACE_EXPRESSION_RE.test(this.source.slice(token.start))) return this.parseCompoundGuarded(() => this.parseCompoundStatement());
			} else if (text === "if") return this.parseCompoundGuarded(() => this.parseIfStatement());
			else if (text === "while" || text === "until") return this.parseCompoundGuarded(() => this.parseWhileStatement());
			else if (text === "for" || text === "select") return this.parseCompoundGuarded(() => this.parseForStatement());
			else if (text === "case") return this.parseCompoundGuarded(() => this.parseCaseStatement());
			else if (text === "function") return this.parseCompoundGuarded(() => this.parseFunctionDefinition());
			else if (text === "[") return this.parseTestCommand();
			else if (text.startsWith("((") && PAREN_TEST_RE.test(text)) return this.parseParenTestCommand();
			else if (DECLARATION_COMMAND_SET.has(text)) return this.parseDeclarationCommand();
			else if (UNSET_COMMAND_SET.has(text)) return this.parseUnsetCommand();
			else if (this.isFunctionDefinitionAhead()) return this.parseCompoundGuarded(() => this.parseFunctionDefinition());
		}
		return this.parseCommand();
	}
	/**
	* Run a compound-statement parser under the scope-depth guard: beyond
	* MAX_PARSE_DEPTH the keyword is parsed as a plain command word instead,
	* which bounds the recursion chain (if → statements → if → …).
	*/
	parseCompoundGuarded(parse) {
		if (this.scopeDepth >= 500) {
			this.hasError = true;
			const fallback = this.parseCommand();
			if (fallback !== null) return fallback;
			const token = this.lexer.next();
			return this.frame("ERROR", token.start, token.end);
		}
		this.scopeDepth++;
		try {
			return parse();
		} finally {
			this.scopeDepth--;
		}
	}
	/** negated_command: `!` followed by a command, test command, assignment
	*  or subshell (the grammar's full choice). */
	parseNegatedCommand() {
		const bang = this.lexer.next();
		const kids = [this.anon("!", bang.start, bang.end)];
		let end = bang.end;
		const token = this.lexer.peek();
		if (token.type === "op" && this.tokenText(token) === "(") {
			const subshell = this.parseSubshell();
			kids.push(subshell);
			end = subshell.end;
		} else if (token.type === "word" && this.tokenText(token) === "[") {
			const test = this.parseTestCommand();
			kids.push(test);
			end = test.end;
		} else if (token.type === "word" && this.tokenText(token).startsWith("((") && PAREN_TEST_RE.test(this.tokenText(token))) {
			const test = this.parseParenTestCommand();
			kids.push(test);
			end = test.end;
		} else {
			const command = this.parseCommand();
			if (command === null) this.hasError = true;
			else {
				kids.push(command);
				end = command.end;
			}
		}
		return this.frame("negated_command", bang.start, end, kids);
	}
	/** subshell: `(` _statements `)` */
	parseSubshell() {
		const open = this.lexer.next();
		if (this.scopeDepth >= 500) {
			this.hasError = true;
			let depth = 1;
			let end = open.end;
			for (;;) {
				const token = this.lexer.next();
				end = token.end;
				if (token.type === "eof") break;
				this.completeHeredocs(token.heredocBodies);
				if (token.type === "op") {
					const op = this.tokenText(token);
					if (op === "(") depth++;
					else if (op === ")") {
						depth--;
						if (depth === 0) break;
					}
				}
			}
			return this.frame("ERROR", open.start, end, [this.anon("(", open.start, open.end)]);
		}
		const kids = [this.anon("(", open.start, open.end)];
		this.scopeDepth++;
		const inner = this.parseStatementList({ stopAtParen: true });
		this.scopeDepth--;
		if (inner.length === 0) this.hasError = true;
		kids.push(...inner);
		let end = this.endOf(inner, open.end);
		const token = this.lexer.peek();
		if (token.type === "op" && this.tokenText(token) === ")") {
			this.lexer.next();
			kids.push(this.anon(")", token.start, token.end));
			end = token.end;
		} else this.hasError = true;
		return this.frame("subshell", open.start, end, kids);
	}
	/** compound_statement: `{` _terminated_statement `}` */
	parseCompoundStatement() {
		const open = this.lexer.next();
		const kids = [this.anon("{", open.start, open.end), ...this.parseStatementList({
			stopWords: STOP_CLOSE_BRACE,
			terminatorRequired: true
		})];
		let end = this.endOf(kids, open.end);
		const token = this.lexer.peek();
		if (token.type === "word" && this.tokenText(token) === "}") {
			this.lexer.next();
			kids.push(this.anon("}", token.start, token.end));
			end = token.end;
		} else this.hasError = true;
		return this.frame("compound_statement", open.start, end, kids);
	}
	/** if_statement: `if` condition `then` body elif* else? `fi` */
	parseIfStatement() {
		const ifToken = this.lexer.next();
		const kids = [this.anon("if", ifToken.start, ifToken.end), ...this.parseStatementList({
			stopWords: STOP_THEN,
			terminatorRequired: true
		})];
		if (!this.consumeKeyword(kids, "then")) {
			this.hasError = true;
			return this.frame("if_statement", ifToken.start, this.endOf(kids, ifToken.end), kids);
		}
		kids.push(...this.parseStatementList({
			stopWords: STOP_IF_BODY,
			terminatorRequired: true
		}));
		while (this.peekKeyword("elif")) kids.push(this.parseElifClause());
		if (this.peekKeyword("else")) kids.push(this.parseElseClause());
		let end = this.endOf(kids, ifToken.end);
		if (this.consumeKeyword(kids, "fi")) end = kids.at(-1).end;
		else this.hasError = true;
		return this.frame("if_statement", ifToken.start, end, kids);
	}
	/** elif_clause: `elif` condition `then` body */
	parseElifClause() {
		const elifToken = this.lexer.next();
		const kids = [this.anon("elif", elifToken.start, elifToken.end), ...this.parseStatementList({
			stopWords: STOP_THEN,
			terminatorRequired: true
		})];
		if (!this.consumeKeyword(kids, "then")) {
			this.hasError = true;
			return this.frame("elif_clause", elifToken.start, this.endOf(kids, elifToken.end), kids);
		}
		kids.push(...this.parseStatementList({
			stopWords: STOP_IF_BODY,
			terminatorRequired: true
		}));
		const end = Math.max(this.endOf(kids, elifToken.end), this.lastTerminatorEnd);
		return this.frame("elif_clause", elifToken.start, end, kids);
	}
	/** else_clause: `else` body */
	parseElseClause() {
		const elseToken = this.lexer.next();
		const kids = [this.anon("else", elseToken.start, elseToken.end), ...this.parseStatementList({
			stopWords: STOP_FI,
			terminatorRequired: true
		})];
		const end = Math.max(this.endOf(kids, elseToken.end), this.lastTerminatorEnd);
		return this.frame("else_clause", elseToken.start, end, kids);
	}
	/** while_statement: (`while` | `until`) condition do_group */
	parseWhileStatement() {
		const kwToken = this.lexer.next();
		const keyword = this.tokenText(kwToken);
		const kids = [this.anon(keyword, kwToken.start, kwToken.end), ...this.parseStatementList({
			stopWords: STOP_DO,
			terminatorRequired: true
		})];
		if (this.peekKeyword("do")) kids.push(this.parseDoGroup());
		else this.hasError = true;
		return this.frame("while_statement", kwToken.start, this.endOf(kids, kwToken.end), kids);
	}
	/** do_group: `do` body `done` */
	parseDoGroup() {
		const doToken = this.lexer.next();
		const kids = [this.anon("do", doToken.start, doToken.end), ...this.parseStatementList({
			stopWords: STOP_DONE,
			terminatorRequired: true
		})];
		let end = this.endOf(kids, doToken.end);
		if (this.consumeKeyword(kids, "done")) end = kids.at(-1).end;
		else this.hasError = true;
		return this.frame("do_group", doToken.start, end, kids);
	}
	/** Consume the terminator between a for-header and its body: `;`/`&`
	*  become anonymous children, newlines are dropped, comments are kept. */
	consumeForTerminator(kids) {
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "newline") {
				this.lexer.next();
				this.completeHeredocs(token.heredocBodies);
				continue;
			}
			if (token.type === "comment") {
				this.lexer.next();
				kids.push(this.frame("comment", token.start, token.end));
				continue;
			}
			if (token.type === "op") {
				const op = this.tokenText(token);
				if (op === ";" || op === "&") {
					this.lexer.next();
					kids.push(this.anon(op, token.start, token.end));
				}
			}
			break;
		}
	}
	/** for_statement: (`for` | `select`) variable (`in` values)? terminator
	*  do_group — or, for `for ((…))`, a c_style_for_statement. */
	parseForStatement() {
		const kwToken = this.lexer.next();
		const keyword = this.tokenText(kwToken);
		const kids = [this.anon(keyword, kwToken.start, kwToken.end)];
		const next = this.lexer.peek();
		if (keyword === "for" && next.type === "word" && this.tokenText(next).startsWith("((")) return this.parseCStyleForStatement(kwToken, kids);
		const varToken = this.lexer.peek();
		if (varToken.type === "word" && /^\w+$/.test(this.tokenText(varToken))) {
			this.lexer.next();
			kids.push(this.frame("variable_name", varToken.start, varToken.end));
		} else this.hasError = true;
		if (this.peekKeyword("in")) {
			const inToken = this.lexer.next();
			const values = [];
			while (this.lexer.peek().type === "word") values.push(this.parseWordArgument());
			if (values.length === 0) {
				this.hasError = true;
				kids.push(this.frame("ERROR", inToken.start, inToken.end, [this.anon("in", inToken.start, inToken.end)]));
			} else {
				kids.push(this.anon("in", inToken.start, inToken.end));
				kids.push(...values);
			}
		}
		this.consumeForTerminator(kids);
		if (this.peekKeyword("do")) kids.push(this.parseDoGroup());
		else this.hasError = true;
		return this.frame("for_statement", kwToken.start, this.endOf(kids, kwToken.end), kids);
	}
	/** c_style_for_statement: `for` `((` init `;` cond `;` update `))`
	*  terminator (do_group | compound_statement). The whole ((…)) header
	*  arrived as one word token (see the lexer). */
	parseCStyleForStatement(kwToken, kids) {
		const header = this.lexer.next();
		const closed = header.end - header.start >= 4 && this.source[header.end - 2] === ")" && this.source[header.end - 1] === ")";
		if (!closed) this.hasError = true;
		kids.push(this.anon("((", header.start, header.start + 2));
		const innerEnd = closed ? header.end - 2 : header.end;
		kids.push(...this.parseCForBody(header.start + 2, innerEnd));
		if (closed) kids.push(this.anon("))", header.end - 2, header.end));
		this.consumeForTerminator(kids);
		if (this.peekKeyword("do")) kids.push(this.parseDoGroup());
		else if (this.peekKeyword("{")) kids.push(this.parseCompoundStatement());
		else this.hasError = true;
		return this.frame("c_style_for_statement", kwToken.start, this.endOf(kids, kwToken.end), kids);
	}
	/** The init/condition/update parts of a c-style for header: three
	*  comma-separated c-expression lists divided by `;`. */
	parseCForBody(start, end) {
		const st = this.newExprState(start, end, "c");
		const kids = [];
		for (let part = 0; part < 3; part++) {
			for (;;) {
				const expression = this.parseExpression(st, 0);
				if (expression !== null) kids.push(expression);
				const token = this.exprPeek(st);
				if (token.kind === "op" && token.text === ",") {
					this.exprNext(st);
					kids.push(this.anon(",", token.start, token.end));
					continue;
				}
				break;
			}
			if (part < 2) {
				const token = this.exprPeek(st);
				if (token.kind === "op" && token.text === ";") {
					this.exprNext(st);
					kids.push(this.anon(";", token.start, token.end));
				} else {
					this.hasError = true;
					break;
				}
			}
		}
		const leftover = this.exprLeftover(st);
		if (leftover !== null) kids.push(leftover);
		return kids;
	}
	/** case_statement: `case` value `in` case_item* `esac` */
	parseCaseStatement() {
		const caseToken = this.lexer.next();
		const kids = [this.anon("case", caseToken.start, caseToken.end)];
		if (this.lexer.peek().type === "word") kids.push(this.parseWordArgument());
		else this.hasError = true;
		this.skipCaseTerminators(kids);
		if (!this.consumeKeyword(kids, "in")) {
			this.hasError = true;
			return this.frame("case_statement", caseToken.start, this.endOf(kids, caseToken.end), kids);
		}
		this.skipCaseTerminators(kids);
		for (;;) {
			for (;;) {
				const token = this.lexer.peek();
				if (token.type === "newline") {
					this.lexer.next();
					this.completeHeredocs(token.heredocBodies);
					continue;
				}
				if (token.type === "comment") {
					this.lexer.next();
					kids.push(this.frame("comment", token.start, token.end));
					continue;
				}
				break;
			}
			const token = this.lexer.peek();
			if (token.type === "eof") {
				this.hasError = true;
				break;
			}
			if (token.type === "word" && this.tokenText(token) === "esac") break;
			const before = this.lexer.pos;
			kids.push(this.parseCaseItem());
			if (this.lexer.pos === before) {
				this.hasError = true;
				this.lexer.next();
			}
			if (this.peekKeyword("esac")) {
				const last = kids.at(-1).children.at(-1);
				if (last !== void 0 && !last.isNamed && (last.type === ";&" || last.type === ";;&")) this.hasError = true;
			}
		}
		let end = this.endOf(kids, caseToken.end);
		if (this.consumeKeyword(kids, "esac")) end = kids.at(-1).end;
		return this.frame("case_statement", caseToken.start, end, kids);
	}
	/** Terminators around `in` / between case items: newlines dropped, `;`/`&`
	*  kept as anonymous children, comments kept. */
	skipCaseTerminators(kids) {
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "newline") {
				this.lexer.next();
				this.completeHeredocs(token.heredocBodies);
				continue;
			}
			if (token.type === "comment") {
				this.lexer.next();
				kids.push(this.frame("comment", token.start, token.end));
				continue;
			}
			if (token.type === "op") {
				const op = this.tokenText(token);
				if (op === ";" || op === "&") {
					this.lexer.next();
					kids.push(this.anon(op, token.start, token.end));
					continue;
				}
			}
			break;
		}
	}
	/**
	* case_item: `(`? pattern (`|` pattern)* `)` statements? terminator?
	* Patterns are literals, except bare words that contain a glob character
	* (* ? [) or that are followed by `|` — those are extglob_pattern nodes,
	* matching the reference scanner.
	*/
	/** case_item: `( pattern (| pattern)* ) statements? terminator?`.
	*  Patterns are scanned character-wise (they may hold extglob groups with
	*  parens the token stream cannot represent) and classified following the
	*  reference scanner: a bare literal is a word (or concatenation pieces),
	*  glob material is one extglob_pattern, and a pattern mixing glob text
	*  with a quote/expansion splits into extglob_pattern pieces around the
	*  construct (the grammar's _extglob_blob). */
	parseCaseItem() {
		const kids = [];
		let token = this.lexer.peek();
		if (token.type === "op" && this.tokenText(token) === "(") {
			this.lexer.next();
			kids.push(this.anon("(", token.start, token.end));
		}
		let firstAlternative = true;
		for (;;) {
			token = this.lexer.peek();
			if (token.type !== "word") {
				this.hasError = true;
				break;
			}
			const alt = this.scanCasePatternEnd(token.start);
			kids.push(...this.parseCasePattern(token.start, alt.end, firstAlternative));
			firstAlternative = false;
			this.lexer.reposition(alt.end);
			token = this.lexer.peek();
			if (token.type === "op" && this.tokenText(token) === "|") {
				this.lexer.next();
				kids.push(this.anon("|", token.start, token.end));
				continue;
			}
			break;
		}
		token = this.lexer.peek();
		if (token.type === "op" && this.tokenText(token) === ")") {
			this.lexer.next();
			kids.push(this.anon(")", token.start, token.end));
		} else this.hasError = true;
		kids.push(...this.parseCaseItemStatements());
		token = this.lexer.peek();
		if (token.type === "op") {
			const op = this.tokenText(token);
			if (op === ";;" || op === ";&" || op === ";;&") {
				this.lexer.next();
				kids.push(this.anon(op, token.start, token.end));
			}
		}
		const start = kids.length > 0 ? kids[0].start : token.start;
		const end = Math.max(this.endOf(kids, token.start), this.lastTerminatorEnd);
		return this.frame("case_item", start, end, kids);
	}
	/** End of one case pattern alternative: the position of the top-level `)`
	*  or `|` (extglob group parens nest). Quote/escape/substitution aware. */
	scanCasePatternEnd(i) {
		const end = this.lexer.rangeEnd;
		let depth = 0;
		let j = i;
		let sinceTick = 0;
		while (j < end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[j];
			if (ch === "\n" || ch === ";") break;
			if (ch === "\\") {
				j += 2;
				continue;
			}
			if (ch === "\"") {
				j = skipDoubleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "'") {
				j = skipSingleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "`") {
				j = skipBacktick(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "$") {
				j = this.skipDollarConstruct(j, end);
				continue;
			}
			if (ch === "(") {
				depth++;
				j++;
				continue;
			}
			if (ch === ")") {
				if (depth === 0) return { end: j };
				depth--;
				j++;
				continue;
			}
			if (ch === "|" && depth === 0) return { end: j };
			if ((ch === " " || ch === "	" || ch === "\r") && depth === 0) return { end: j };
			j++;
		}
		return { end: j };
	}
	/** Build the frames for one case pattern alternative. The extglob_blob
	*  piece split (glob text around a quote/expansion) only applies to the
	*  FIRST alternative — after `|` the reference keeps such patterns as
	*  plain concatenations. */
	parseCasePattern(start, end, allowBlob) {
		const raw = this.text(start, end);
		if (/[?*+@!.]\(/.exec(raw) !== null) {
			if (this.extglobGroupAccepted(start, end)) return [this.frame("extglob_pattern", start, end)];
			this.hasError = true;
			return [this.frame("ERROR", start, end)];
		}
		if (!/["'$`]/.test(raw)) {
			if (this.isBareGlobPattern(start, end)) return [this.frame("extglob_pattern", start, end)];
			return [this.parseLiteral(start, end)];
		}
		if (allowBlob) {
			const pieces = this.parseExtglobBlob(start, end);
			if (pieces !== null) return pieces;
		}
		return [this.parseLiteral(start, end)];
	}
	/**
	* Whether the extglob scanner accepts a group-containing pattern
	* (scanner.c's first/second character rules): the first character must be
	* a letter or one of `?*+@!-)\.[` (a leading escape consumes the escaped
	* space/quote with it, plus one more character), and the character at the
	* scanner's check position must be alphanumeric or one of `([?/\_*`.
	*/
	extglobGroupAccepted(start, end) {
		const isAlpha = (ch) => /[A-Za-z]/.test(ch);
		const isAlnum = (ch) => /[A-Za-z0-9]/.test(ch);
		const c0 = this.source[start];
		if (!isAlpha(c0) && !"?*+@!-)\\.[".includes(c0)) return false;
		if (c0 === "[") return true;
		let check = start + 1;
		if (c0 === "\\") {
			const after = this.source[start + 1];
			if (after === void 0 || !(after === " " || after === "	" || after === "\r" || after === "\"")) return false;
			check = start + 3;
		}
		if (check >= end) return false;
		const ch = this.source[check];
		return isAlnum(ch) || "([?/\\_*".includes(ch);
	}
	/**
	* Whether a bare case pattern (no quotes, substitutions or groups) is an
	* extglob_pattern in the reference, derived from scanner.c's
	* extglob_pattern scanner (the same source as isTestExtglob for `[[ ]]`
	* right sides) and verified against the wasm build on an ~90-pattern
	* matrix (foo_bar/word1/abc1d/v2.0/a1/a_ → glob; abc/a.b/1a/é/a-b → word):
	*  1. the first character must be a (Unicode) letter or one of
	*     `?*+@!-)\.[`, else the pattern is a literal;
	*  2. a leading single dash makes the pattern a word when the rest is
	*     plain alphanumerics (the scanner's special-variable branch eats
	*     the `-` before the glob scan: `-o`, `-xy`, `-abc` → word, `-1` →
	*     number); `--anything` is a glob, and so is a single dash with an
	*     inner dash run (`-x-`, `-x-y`, `-x-y-z` → glob) unless the inner
	*     dashes are doubled (`-x--` → word);
	*  3. single-character patterns use the scanner's early exits: a letter
	*     before `)` is a word, anything else (and anything before `|` or
	*     whitespace) is a glob;
	*  4. a dash in second position is consumed together with its
	*     alphanumeric run BEFORE the validity check; the pattern is a word
	*     when the run ends the pattern directly before `)` (`a-b)`, `z-)`)
	*     or is followed by `.` / a character that is not valid pattern
	*     material (`a-b-c`). Before `|` or whitespace the glob survives
	*     (`a-b|`, `a-b `);
	*  5. the second character must be alphanumeric or one of `([?/\_*`
	*     (`*.txt`, `a.b`, `q+w`, `a:b` → word; skipped for a leading `[`);
	*  6. ending quirk: a pattern directly followed by `|` is always a glob;
	*  7. otherwise the pattern is a glob iff some character counts as glob
	*     material: the first character when it is not a letter, or any later
	*     character that is neither a letter nor `.` (digits and `_` count —
	*     `foo_bar`, `abc1d` are globs; `abc`, `foo.txt` are words).
	*/
	isBareGlobPattern(start, end) {
		const raw = this.text(start, end);
		if (raw.includes("\\")) return false;
		if (NUMBER_RE.test(raw)) return false;
		const isAlpha = (ch) => /^\p{L}$/u.test(ch);
		const isAlnum = (ch) => /^[\p{L}\p{N}]$/u.test(ch);
		const next = this.source[end] ?? "";
		const c0 = raw[0];
		if (!isAlpha(c0) && !"?*+@!-)\\.[".includes(c0)) return false;
		if (c0 === "-") {
			if (raw.length > 1 && raw[1] === "-") return true;
			let innerDash = -1;
			for (let i = 1; i < raw.length; i++) if (raw[i] === "-") {
				innerDash = i;
				break;
			}
			if (innerDash === -1) return false;
			return raw[innerDash + 1] !== "-";
		}
		if (raw.length === 1) {
			if (next === ")") return !isAlpha(c0);
			if (next === "|" || next === " " || next === "	" || next === "\r" || next === "\n" || next === "") return true;
		}
		if (raw.length > 1) {
			let p = 1;
			if (raw[1] === "-") {
				let i = 2;
				while (i < raw.length && isAlnum(raw[i])) i++;
				if (i >= raw.length) {
					if (next === ")") return false;
					return true;
				}
				const after = raw[i];
				if (after === "." || after === "\\") return false;
				if (!isAlnum(after) && !"([?/\\_*".includes(after)) return false;
				p = i;
			}
			if (c0 !== "[" && p === 1 && !isAlnum(raw[1]) && !"([?/\\_*".includes(raw[1])) return false;
		}
		if (next === "|") return true;
		if (!isAlpha(c0)) return true;
		for (let i = 1; i < raw.length; i++) {
			const ch = raw[i];
			if (ch !== "." && !isAlpha(ch)) return true;
		}
		return false;
	}
	/**
	* The _extglob_blob shape: extglob_pattern pieces around ONE construct
	* (string / raw_string / expansion / command_substitution). Returns null
	* when the leading bare run does not qualify as a glob (the pattern is a
	* plain concatenation in the reference) or the shape does not fit.
	*/
	parseExtglobBlob(start, end, leadValidator) {
		let i = start;
		while (i < end) {
			const ch = this.source[i];
			if (ch === "\\") {
				i += 2;
				continue;
			}
			if (ch === "\"" || ch === "'" || ch === "`" || ch === "$") break;
			i++;
		}
		if (i >= end || i === start) return null;
		const leadText = this.text(start, i);
		if (!(leadValidator !== void 0 ? leadValidator(start, i) : leadText.includes("\\") ? /[*?[]/.test(leadText) : this.isBareGlobPattern(start, i))) return null;
		const lead = this.frame("extglob_pattern", start, i);
		let construct;
		let next;
		const ch = this.source[i];
		if (ch === "\"") [construct, next] = this.parseString(i, end);
		else if (ch === "'") {
			next = skipSingleQuoted(this.source, this.budget, i, end);
			construct = this.frame("raw_string", i, next);
		} else if (ch === "`") [construct, next] = this.parseBacktickSubstitution(i, end);
		else {
			const dollar = this.parseDollar(i, end);
			if (dollar === null) return null;
			[construct, next] = dollar;
		}
		if (next >= end) return [lead, construct];
		const trail = this.frame("extglob_pattern", next, end);
		return [
			lead,
			construct,
			trail
		];
	}
	/** case_item statements with the esac-argument guard active (see
	*  caseItemDepth). */
	parseCaseItemStatements() {
		this.caseItemDepth++;
		try {
			return this.parseStatementList({
				stopWords: STOP_ESAC,
				stopOps: CASE_TERMINATION_OPS
			});
		} finally {
			this.caseItemDepth--;
		}
	}
	/** function_definition: (`function`)? name (`()`)? body redirect?
	*  The body is a compound_statement, subshell, test_command or
	*  if_statement (the grammar's full choice). */
	parseFunctionDefinition() {
		const kids = [];
		const first = this.lexer.next();
		if (this.tokenText(first) === "function") {
			kids.push(this.anon("function", first.start, first.end));
			const nameToken = this.lexer.peek();
			if (nameToken.type === "word") {
				this.lexer.next();
				kids.push(this.frame("word", nameToken.start, nameToken.end));
			} else this.hasError = true;
			this.consumeParenPair(kids);
		} else {
			kids.push(this.frame("word", first.start, first.end));
			this.consumeParenPair(kids);
		}
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "newline") {
				this.lexer.next();
				this.completeHeredocs(token.heredocBodies);
				continue;
			}
			if (token.type === "comment") {
				this.lexer.next();
				kids.push(this.frame("comment", token.start, token.end));
				continue;
			}
			break;
		}
		const token = this.lexer.peek();
		if (token.type === "word" && this.tokenText(token) === "{") kids.push(this.parseCompoundStatement());
		else if (token.type === "op" && this.tokenText(token) === "(") kids.push(this.parseSubshell());
		else if (token.type === "word" && this.tokenText(token) === "[") kids.push(this.parseTestCommand());
		else if (token.type === "word" && this.tokenText(token) === "if") kids.push(this.parseIfStatement());
		else this.hasError = true;
		const redirect = this.lexer.peek();
		if (redirect.type === "io_number") kids.push(this.parseRedirect());
		else if (redirect.type === "op") {
			const op = this.tokenText(redirect);
			if (isFileRedirectOp(op) || op === "<<<") kids.push(this.parseRedirect());
		}
		return this.frame("function_definition", kids[0].start, this.endOf(kids, first.end), kids);
	}
	/** Consume a `(` `)` pair (blanks allowed between) as anonymous children
	*  when present. */
	consumeParenPair(kids) {
		const open = this.lexer.peek();
		if (open.type !== "op" || this.tokenText(open) !== "(") return;
		const close = this.lexer.peekAt(1);
		if (close.type !== "op" || this.tokenText(close) !== ")") return;
		this.lexer.next();
		this.lexer.next();
		kids.push(this.anon("(", open.start, open.end));
		kids.push(this.anon(")", close.start, close.end));
	}
	/** Lookahead for the `name() body` function form: a non-reserved word
	*  followed by `(` `)` and a valid body start (`{`, `(`, `[`, `if`),
	*  possibly across newlines. Without a valid body start the tokens belong
	*  to a plain command (`foo () ls` is command + ERROR in the reference). */
	isFunctionDefinitionAhead() {
		const name = this.lexer.peek();
		const text = this.tokenText(name);
		if (!FUNCTION_NAME_RE.test(text) || RESERVED_WORD_SET.has(text)) return false;
		const open = this.lexer.peekAt(1);
		if (open.type !== "op" || this.tokenText(open) !== "(") return false;
		const close = this.lexer.peekAt(2);
		if (close.type !== "op" || this.tokenText(close) !== ")") return false;
		for (let n = 3;; n++) {
			const token = this.lexer.peekAt(n);
			if (token.type === "newline" || token.type === "comment") continue;
			if (token.type === "op" && this.tokenText(token) === "(") return true;
			if (token.type === "word") {
				const word = this.tokenText(token);
				return word === "{" || word === "[" || word === "if";
			}
			return false;
		}
	}
	/** declaration_command: (`declare` | `typeset` | `export` | `readonly` |
	*  `local`) (variable_assignment | literal | variable_name)* */
	parseDeclarationCommand() {
		const kwToken = this.lexer.next();
		const kids = [this.anon(this.tokenText(kwToken), kwToken.start, kwToken.end)];
		for (;;) {
			const token = this.lexer.peek();
			if (token.type !== "word") break;
			const text = this.tokenText(token);
			if (ASSIGNMENT_RE.test(text)) {
				this.lexer.next();
				kids.push(this.parseVariableAssignment(token));
			} else if (this.isSubscriptAssignmentAhead(token)) kids.push(this.parseSubscriptAssignment());
			else if (IDENTIFIER_RE.test(text)) {
				this.lexer.next();
				kids.push(this.frame("variable_name", token.start, token.end));
			} else kids.push(this.parseWordArgument());
		}
		return this.frame("declaration_command", kwToken.start, this.endOf(kids, kwToken.end), kids);
	}
	/** unset_command: (`unset` | `unsetenv`) (literal | variable_name)* */
	parseUnsetCommand() {
		const kwToken = this.lexer.next();
		const kids = [this.anon(this.tokenText(kwToken), kwToken.start, kwToken.end)];
		for (;;) {
			const token = this.lexer.peek();
			if (token.type !== "word") break;
			const text = this.tokenText(token);
			if (IDENTIFIER_RE.test(text)) {
				this.lexer.next();
				kids.push(this.frame("variable_name", token.start, token.end));
			} else kids.push(this.parseWordArgument());
		}
		return this.frame("unset_command", kwToken.start, this.endOf(kids, kwToken.end), kids);
	}
	/**
	* command: leading variable_assignment / redirect prefix, command_name,
	* then arguments, inline herestring redirects and a trailing subshell
	* (`foo (ls)` keeps the subshell inside the command, as the reference
	* does). Returns null when no command name is present and nothing was
	* consumed; a nameless prefix is assembled into variable_assignment(s) /
	* redirected_statement here.
	*/
	parseCommand() {
		const prefix = [];
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "word" && ASSIGNMENT_RE.test(this.tokenText(token))) {
				this.lexer.next();
				prefix.push(this.parseVariableAssignment(token));
				continue;
			}
			if (token.type === "word" && this.isSubscriptAssignmentAhead(token)) {
				prefix.push(this.parseSubscriptAssignment());
				continue;
			}
			if (token.type === "io_number") {
				prefix.push(this.parseRedirect(1));
				continue;
			}
			if (token.type === "op") {
				const op = this.tokenText(token);
				if (isFileRedirectOp(op) || op === "<<<") {
					prefix.push(this.parseRedirect(1));
					continue;
				}
			}
			break;
		}
		if (this.lexer.peek().type !== "word") {
			if (prefix.length === 0) return null;
			return this.assembleNamelessPrefix(prefix);
		}
		const start = prefix.length > 0 ? prefix[0].start : this.lexer.peek().start;
		const [nameStart, nameEnd] = this.consumeWordRun();
		const name = this.frame("command_name", nameStart, nameEnd, [this.parseLiteral(nameStart, nameEnd)]);
		const command = this.frame("command", start, nameEnd, [...prefix, name]);
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "word") {
				if (this.caseItemDepth > 0 && this.tokenText(token) === "esac") break;
				for (const argument of this.parseCommandArgument()) {
					this.addKid(command, argument);
					command.end = argument.end;
				}
				continue;
			}
			if (token.type === "op" && this.tokenText(token) === "<<<") {
				const herestring = this.parseHerestringRedirect(null);
				this.addKid(command, herestring);
				command.end = herestring.end;
				continue;
			}
			if (token.type === "op" && this.tokenText(token) === "(") {
				const subshell = this.parseSubshell();
				this.addKid(command, subshell);
				command.end = subshell.end;
				continue;
			}
			break;
		}
		return command;
	}
	/** Consume a run of adjacent word tokens; returns [start, end). */
	consumeWordRun() {
		const first = this.lexer.next();
		let end = first.end;
		for (;;) {
			const token = this.lexer.peek();
			if (token.type !== "word" || token.start !== end) break;
			this.lexer.next();
			end = token.end;
		}
		return [first.start, end];
	}
	/** One command argument: normally one literal, but `$"…"` (translated
	*  string) is TWO arguments — an anonymous `$` plus the string — because
	*  a bare dollar cannot start a concatenation in the reference grammar
	*  (tree-sitter-bash 0.25.0 never produces translated_string). */
	parseCommandArgument() {
		const [start, end] = this.consumeWordRun();
		if (this.source[start] === "$" && this.source[start + 1] === "\"" && start + 1 < end) return [this.anon("$", start, start + 1), this.parseLiteral(start + 1, end)];
		return [this.parseLiteral(start, end)];
	}
	/** A prefix of assignments/redirects with no command name:
	*  `FOO=bar`, `A=1 B=2`, `> out`, `> out FOO=bar`. */
	assembleNamelessPrefix(prefix) {
		if (prefix.filter((f) => f.type === "variable_assignment").length === prefix.length) {
			if (prefix.length === 1) return prefix[0];
			return this.frame("variable_assignments", prefix[0].start, prefix.at(-1).end, prefix);
		}
		return this.frame("redirected_statement", prefix[0].start, prefix.at(-1).end, prefix);
	}
	/** True when a subscripted assignment (`arr[0]=x`, `a[i+1]+=2`) starts at
	*  the peeked word token. */
	isSubscriptAssignmentAhead(token) {
		if (!IDENTIFIER_RE.test(this.tokenText(token))) return false;
		return SUBSCRIPT_ASSIGNMENT_RE.test(this.source.slice(token.start));
	}
	/** variable_assignment with a subscript name: `arr[0]=x`, `a[i+1]+=2`.
	*  The tokens are the name, `[`, index pieces, `]` and a word starting
	*  with the operator; ranges come from a regex over the source. */
	parseSubscriptAssignment() {
		const start = this.lexer.peek().start;
		const match = SUBSCRIPT_ASSIGNMENT_RE.exec(this.source.slice(start));
		const nameEnd = start + match[1].length;
		const indexStart = nameEnd + 1;
		const indexEnd = indexStart + match[2].length;
		const opStart = indexEnd + 1;
		const opEnd = opStart + match[3].length;
		let valueEnd = opEnd;
		for (;;) {
			const token = this.lexer.peek();
			if (token.start >= opEnd) break;
			this.lexer.next();
			valueEnd = Math.max(valueEnd, token.end);
		}
		for (;;) {
			const token = this.lexer.peek();
			if (token.type !== "word" || token.start !== valueEnd) break;
			this.lexer.next();
			valueEnd = token.end;
		}
		const subscriptKids = [this.frame("variable_name", start, nameEnd), this.anon("[", nameEnd, indexStart)];
		if (indexEnd > indexStart) subscriptKids.push(this.parseLiteral(indexStart, indexEnd));
		else this.hasError = true;
		subscriptKids.push(this.anon("]", indexEnd, opStart));
		const kids = [this.frame("subscript", start, opStart, subscriptKids), this.anon(match[3], opStart, opEnd)];
		if (valueEnd > opEnd) kids.push(this.parseLiteral(opEnd, valueEnd));
		return this.frame("variable_assignment", start, valueEnd, kids);
	}
	/** variable_assignment: NAME ( = | += ) value — the word token is split
	*  into variable_name, the operator, and a value parsed from the rest of
	*  the token plus any ADJACENT word tokens (the lexer splits { } [ ] out
	*  as single-character tokens, so `x={1..5}` and `x=a{b}` are single
	*  assignments). An empty value followed immediately by `(` is an array
	*  literal (`arr=(a b)`). */
	parseVariableAssignment(token) {
		const text = this.tokenText(token);
		const match = ASSIGNMENT_SPLIT_RE.exec(text);
		const nameEnd = token.start + match[1].length;
		const opEnd = nameEnd + match[2].length;
		const kids = [this.frame("variable_name", token.start, nameEnd), this.anon(match[2], nameEnd, opEnd)];
		let valueEnd = token.end;
		for (;;) {
			const next = this.lexer.peek();
			if (next.type !== "word" || next.start !== valueEnd) break;
			this.lexer.next();
			valueEnd = next.end;
		}
		if (valueEnd > opEnd) {
			kids.push(this.parseLiteral(opEnd, valueEnd));
			return this.frame("variable_assignment", token.start, valueEnd, kids);
		}
		const next = this.lexer.peek();
		if (next.type === "op" && this.tokenText(next) === "(" && next.start === token.end) {
			const array = this.parseArray();
			kids.push(array);
			return this.frame("variable_assignment", token.start, array.end, kids);
		}
		return this.frame("variable_assignment", token.start, token.end, kids);
	}
	/** array: `(` literal* `)` — the elements of an array assignment. */
	parseArray() {
		const open = this.lexer.next();
		const kids = [this.anon("(", open.start, open.end)];
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "word") {
				kids.push(this.parseWordArgument());
				continue;
			}
			if (token.type === "newline") {
				this.lexer.next();
				this.completeHeredocs(token.heredocBodies);
				continue;
			}
			if (token.type === "comment") {
				this.lexer.next();
				kids.push(this.frame("comment", token.start, token.end));
				continue;
			}
			if (token.type === "op" && this.tokenText(token) === ")") {
				this.lexer.next();
				kids.push(this.anon(")", token.start, token.end));
				return this.frame("array", open.start, token.end, kids);
			}
			this.hasError = true;
			return this.frame("array", open.start, this.endOf(kids, open.end), kids);
		}
	}
	/** Parse one redirect with an optional io_number descriptor prefix already
	*  peeked. Dispatches to file_redirect / herestring / heredoc handling.
	*  `maxDestinations` limits greedy destination consumption (command-prefix
	*  redirects take exactly one). */
	parseRedirect(maxDestinations = Number.POSITIVE_INFINITY) {
		let descriptor = null;
		let token = this.lexer.peek();
		if (token.type === "io_number") {
			this.lexer.next();
			descriptor = this.frame("file_descriptor", token.start, token.end);
			token = this.lexer.peek();
		}
		if (token.type !== "op") {
			this.hasError = true;
			const stray = descriptor ?? this.frame("ERROR", token.start, token.end);
			return this.frame("ERROR", stray.start, stray.end, descriptor === null ? [] : [stray]);
		}
		const op = this.tokenText(token);
		if (op === "<<" || op === "<<-") return this.noHeredoc ? this.parseBrokenHeredoc(descriptor) : this.parseHeredocRedirect(descriptor);
		if (op === "<<<") return this.parseHerestringRedirect(descriptor);
		if (isFileRedirectOp(op)) return this.parseFileRedirect(descriptor, maxDestinations);
		this.hasError = true;
		const stray = descriptor ?? this.anon(op, token.start, token.end);
		return this.frame("ERROR", stray.start, stray.end, [stray]);
	}
	/** file_redirect: [fd] op destination* — `>&-`/`<&-` take no destination.
	*  In command-prefix position only one destination is taken (`> a cmd x`
	*  makes `cmd` the command_name); after the command name the redirect is
	*  greedy, matching tree-sitter-bash (`cmd > out arg` puts both words in
	*  the redirect). */
	parseFileRedirect(descriptor, maxDestinations = Number.POSITIVE_INFINITY) {
		const opToken = this.lexer.next();
		const op = this.tokenText(opToken);
		const kids = [];
		if (descriptor !== null) kids.push(descriptor);
		kids.push(this.anon(op, opToken.start, opToken.end));
		let end = opToken.end;
		if (op === ">&-" || op === "<&-") {
			if (this.lexer.peek().type === "word") {
				const destination = this.parseWordArgument();
				kids.push(destination);
				end = destination.end;
			}
		} else {
			let destinations = 0;
			while (destinations < maxDestinations && this.lexer.peek().type === "word") {
				const destination = this.parseWordArgument();
				kids.push(destination);
				end = destination.end;
				destinations++;
			}
			if (destinations === 0) this.hasError = true;
		}
		return this.frame("file_redirect", descriptor?.start ?? opToken.start, end, kids);
	}
	/** herestring_redirect: [fd] `<<<` literal */
	parseHerestringRedirect(descriptor) {
		const opToken = this.lexer.next();
		const kids = [];
		if (descriptor !== null) kids.push(descriptor);
		kids.push(this.anon("<<<", opToken.start, opToken.end));
		let end = opToken.end;
		if (this.lexer.peek().type === "word") {
			const value = this.parseWordArgument();
			kids.push(value);
			end = value.end;
		} else this.hasError = true;
		return this.frame("herestring_redirect", descriptor?.start ?? opToken.start, end, kids);
	}
	/**
	* heredoc_redirect: [fd] (`<<` | `<<-`) heredoc_start, then the rest of
	* the line (arguments, redirects, a pipeline or &&/|| tail, and `;`/`&`
	* separated follow-up statements) absorbed into the redirect — matching
	* tree-sitter-bash's grammar, which swallows all of these into
	* heredoc_redirect.
	*
	* Only ONE heredoc may be registered per line region: a second `<<`
	* (or a `<<` inside a swallowed follow-up statement) cannot be
	* represented as a tree — its body would have to sit inside a node whose
	* range interleaves with the first heredoc's siblings. tree-sitter-bash
	* 0.25.0 errors on `cat <<A <<B` for the same reason. The parser degrades
	* such operators to ERROR nodes (see parseBrokenHeredoc) and leaves the
	* "body" lines to be parsed as ordinary commands, mirroring the
	* reference's recovery shape.
	*
	* The body/end nodes are attached later by completeHeredocs(), when the
	* lexer reports the bodies scanned after the end of the line.
	*/
	parseHeredocRedirect(descriptor) {
		const opToken = this.lexer.next();
		const op = this.tokenText(opToken);
		const kids = [];
		if (descriptor !== null) kids.push(descriptor);
		kids.push(this.anon(op, opToken.start, opToken.end));
		const redirect = this.frame("heredoc_redirect", descriptor?.start ?? opToken.start, opToken.end, kids);
		const startToken = this.lexer.peek();
		if (startToken.type !== "word") {
			this.hasError = true;
			return redirect;
		}
		this.lexer.next();
		this.addKid(redirect, this.frame("heredoc_start", startToken.start, startToken.end));
		redirect.end = startToken.end;
		const spec = extractHeredocSpec(this.tokenText(startToken), op === "<<-");
		this.lexer.queueHeredoc(spec);
		this.heredocQueue.push({
			frame: redirect,
			spec
		});
		const saved = this.noHeredoc;
		this.noHeredoc = true;
		try {
			this.swallowAfterHeredoc(redirect);
		} finally {
			this.noHeredoc = saved;
		}
		return redirect;
	}
	/** A `<<`/`<<-` where another heredoc is already open on this line (see
	*  parseHeredocRedirect): recover with an ERROR node and do NOT queue a
	*  body, so the following lines parse as ordinary commands. */
	parseBrokenHeredoc(descriptor) {
		this.hasError = true;
		const opToken = this.lexer.next();
		const kids = [];
		if (descriptor !== null) kids.push(descriptor);
		kids.push(this.anon(this.tokenText(opToken), opToken.start, opToken.end));
		let end = opToken.end;
		if (this.lexer.peek().type === "word") {
			const word = this.parseWordArgument();
			kids.push(word);
			end = word.end;
		}
		return this.frame("ERROR", descriptor?.start ?? opToken.start, end, kids);
	}
	/** Absorb the rest of the heredoc's line into the redirect frame. */
	swallowAfterHeredoc(redirect) {
		for (;;) {
			const token = this.lexer.peek();
			if (token.type === "word") {
				const argument = this.parseWordArgument();
				this.addKid(redirect, argument);
				redirect.end = argument.end;
				continue;
			}
			if (token.type === "io_number") {
				const frame = this.parseRedirect();
				this.addKid(redirect, frame);
				redirect.end = frame.end;
				continue;
			}
			if (token.type !== "op") return;
			const op = this.tokenText(token);
			if (op === "<<" || op === "<<-") {
				const broken = this.parseRedirect();
				this.addKid(redirect, broken);
				redirect.end = broken.end;
				continue;
			}
			if (isFileRedirectOp(op) || op === "<<<") {
				const frame = this.parseRedirect();
				this.addKid(redirect, frame);
				redirect.end = frame.end;
				continue;
			}
			if (op === "|" || op === "|&") {
				this.lexer.next();
				const kids = [this.anon(op, token.start, token.end)];
				let end = token.end;
				if (this.isStatementStart(this.lexer.peek())) {
					const inner = this.parsePipelineTail(this.parseStatementNotPipeline());
					kids.push(inner);
					end = inner.end;
				} else this.hasError = true;
				const pipeline = this.frame("pipeline", token.start, end, kids);
				this.addKid(redirect, pipeline);
				redirect.end = pipeline.end;
				continue;
			}
			if (op === "&&" || op === "||") {
				this.lexer.next();
				this.addKid(redirect, this.anon(op, token.start, token.end));
				redirect.end = token.end;
				if (this.isStatementStart(this.lexer.peek())) {
					const right = this.parsePipeline();
					this.addKid(redirect, right);
					redirect.end = right.end;
				} else this.hasError = true;
				continue;
			}
			if (op === ";" || op === "&" || op === ";;") {
				this.lexer.next();
				this.addKid(redirect, this.anon(op, token.start, token.end));
				redirect.end = token.end;
				if (this.isStatementStart(this.lexer.peek())) {
					const statement = this.parseList();
					this.addKid(redirect, statement);
					redirect.end = statement.end;
				}
				continue;
			}
			return;
		}
	}
	/** Attach scanned bodies to pending heredoc redirects, in queue order. */
	completeHeredocs(bodies) {
		for (const body of bodies) {
			const pending = this.heredocQueue.shift();
			if (pending === void 0) continue;
			const { frame, spec } = pending;
			const content = spec.quoted ? [] : this.parseHeredocContent(body.bodyStart, body.bodyEnd);
			this.addKid(frame, this.frame("heredoc_body", body.bodyStart, body.bodyEnd, content));
			let end = body.bodyEnd;
			if (body.found) {
				this.addKid(frame, this.frame("heredoc_end", body.endStart, body.endEnd));
				end = body.endEnd;
			} else this.hasError = true;
			frame.end = end;
			for (let parent = frame.parent; parent !== null; parent = parent.parent) if (parent.end < end) parent.end = end;
		}
	}
	/** Pendings that never got a body (scope ended first): close them empty. */
	failOpenHeredocs() {
		for (const pending of this.heredocQueue.splice(0)) {
			this.hasError = true;
			const at = pending.frame.end;
			this.addKid(pending.frame, this.frame("heredoc_body", at, at));
		}
	}
	/** Parse one argument/destination word. Adjacent word tokens (the lexer
	*  splits { } [ ] out as single-character tokens) merge back into a single
	*  literal, so `a{b}` is one concatenation argument. */
	parseWordArgument() {
		const [start, end] = this.consumeWordRun();
		return this.parseLiteral(start, end);
	}
	/**
	* _literal over a source range: a single word/number/string/expansion/…,
	* or a concatenation of adjacent pieces. The single characters { } [ ]
	* become their own word pieces, matching tree-sitter-bash's
	* _special_character alias — except `{N..M}` (digits only), which is a
	* brace_expression, and a leading `((…))`, which is an arithmetic command.
	*
	* Guarded by literalDepth: parseLiteral ↔ parseString / parseExpansion
	* recurse through parseDollar, and unlike command substitutions (which
	* spawn depth-tracked sub-parsers) that chain stays inside one Parser, so
	* it needs its own counter.
	*/
	parseLiteral(start, end) {
		if (this.literalDepth >= 500) {
			this.hasError = true;
			return this.frame("ERROR", start, end);
		}
		this.literalDepth++;
		try {
			return this.parseLiteralPieces(start, end);
		} finally {
			this.literalDepth--;
		}
	}
	parseLiteralPieces(start, end) {
		const pieces = [];
		let i = start;
		while (i < end) {
			this.budget.progress();
			const ch = this.source[i];
			if (ch === "\"") {
				const [piece, next] = this.parseString(i, end);
				pieces.push(piece);
				i = next;
				continue;
			}
			if (ch === "'") {
				const close = skipSingleQuoted(this.source, this.budget, i, end);
				if (close >= end && this.source[close - 1] !== "'") this.hasError = true;
				pieces.push(this.frame("raw_string", i, close));
				i = close;
				continue;
			}
			if (ch === "`") {
				const [piece, next] = this.parseBacktickSubstitution(i, end);
				pieces.push(piece);
				i = next;
				continue;
			}
			if (ch === "$") {
				if (this.source[i + 1] === "\"" && i === start) {
					const [translated, next] = this.parseString(i + 1, end);
					pieces.push(this.frame("translated_string", i, next, [this.anon("$", i, i + 1), translated]));
					i = next;
					continue;
				}
				const dollar = this.parseDollar(i, end);
				if (dollar !== null) {
					pieces.push(dollar[0]);
					i = dollar[1];
				} else {
					pieces.push(this.anon("$", i, i + 1));
					i++;
				}
				continue;
			}
			if ((ch === "<" || ch === ">") && this.source[i + 1] === "(" && i + 1 < end) {
				const [piece, next] = this.parseProcessSubstitution(i, end);
				pieces.push(piece);
				i = next;
				continue;
			}
			if (ch === "(" && this.source[i + 1] === "(" && i + 1 < end) {
				const [piece, next] = this.parseParenArithmetic(i, end);
				pieces.push(piece);
				i = next;
				continue;
			}
			if (ch === "{") {
				const brace = BRACE_EXPRESSION_RE.exec(this.source.slice(i, end));
				if (brace !== null) {
					const [full, low, high] = brace;
					const lowStart = i + 1;
					const highStart = lowStart + low.length + 2;
					const close = highStart + high.length;
					pieces.push(this.frame("brace_expression", i, i + full.length, [
						this.anon("{", i, lowStart),
						this.frame("number", lowStart, lowStart + low.length),
						this.anon("..", lowStart + low.length, highStart),
						this.frame("number", highStart, close),
						this.anon("}", close, close + 1)
					]));
					i += full.length;
					continue;
				}
				pieces.push(this.frame("word", i, i + 1));
				i++;
				continue;
			}
			if (ch === "}" || ch === "[" || ch === "]") {
				pieces.push(this.frame("word", i, i + 1));
				i++;
				continue;
			}
			let j = i;
			let sinceTick = 0;
			while (j < end) {
				if (++sinceTick >= SCAN_TICK_INTERVAL) {
					this.budget.progress();
					sinceTick = 0;
				}
				const next = this.source[j];
				if (next === "\"" || next === "'" || next === "`" || next === "$") break;
				if (next === "{" || next === "}" || next === "[" || next === "]") break;
				if ((next === "<" || next === ">") && this.source[j + 1] === "(" && j + 1 < end) break;
				if (next === "(" && this.source[j + 1] === "(" && j + 1 < end) break;
				if (next === "\\" && j + 1 < end) {
					j += 2;
					continue;
				}
				j++;
			}
			if (j === i) j++;
			const numeric = NUMBER_RE.test(this.text(i, j));
			pieces.push(this.frame(numeric ? "number" : "word", i, j));
			i = j;
		}
		if (pieces.length === 1) {
			const only = pieces[0];
			if (only.type === "word" && NUMBER_RE.test(this.text(only.start, only.end))) return this.frame("number", only.start, only.end);
			return only;
		}
		return this.frame("concatenation", start, end, pieces);
	}
	/** string: " … " with string_content chunks and expansions inside. */
	parseString(start, rangeEnd) {
		const string = this.frame("string", start, start + 1, [this.anon("\"", start, start + 1)]);
		let chunkStart = start + 1;
		let i = start + 1;
		const flushChunk = (upto) => {
			if (upto > chunkStart) this.addKid(string, this.frame("string_content", chunkStart, upto));
		};
		/** A whitespace-only chunk is absorbed into the next construct's opener
		*  (` " ${x}"` → (${) token " ${"), or into the closing quote after an
		*  expansion (`"$x "` → (") token " \"") — the reference scanner never
		*  emits a whitespace-only string_content at those positions. Leaf
		*  constructs without an opener token (ansi_c_string) cannot absorb. */
		const whitespaceOnlyChunk = (upto) => {
			if (upto <= chunkStart) return false;
			return /^[ \t\r]+$/.test(this.source.slice(chunkStart, upto));
		};
		const absorbInto = (piece) => {
			const first = piece.children[0];
			if (first === void 0) return false;
			piece.start = chunkStart;
			first.start = chunkStart;
			return true;
		};
		let sinceTick = 0;
		while (i < rangeEnd) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[i];
			if (ch === "\"") {
				const last = string.children.at(-1);
				if (whitespaceOnlyChunk(i) && last !== void 0 && last.isNamed && last.type !== "string_content") this.addKid(string, this.anon("\"", chunkStart, i + 1));
				else {
					flushChunk(i);
					this.addKid(string, this.anon("\"", i, i + 1));
				}
				string.end = i + 1;
				return [string, i + 1];
			}
			if (ch === "\\") {
				i += 2;
				continue;
			}
			if (ch === "$") {
				const dollar = this.parseDollar(i, rangeEnd);
				if (dollar !== null) {
					if (!(whitespaceOnlyChunk(i) && absorbInto(dollar[0]))) flushChunk(i);
					this.addKid(string, dollar[0]);
					i = dollar[1];
					chunkStart = i;
					continue;
				}
				flushChunk(i);
				this.addKid(string, this.anon("$", i, i + 1));
				i++;
				chunkStart = i;
				continue;
			}
			if (ch === "`") {
				flushChunk(i);
				const [piece, next] = this.parseBacktickSubstitution(i, rangeEnd);
				this.addKid(string, piece);
				i = next;
				chunkStart = i;
				continue;
			}
			i++;
		}
		this.hasError = true;
		flushChunk(rangeEnd);
		string.end = rangeEnd;
		return [string, rangeEnd];
	}
	/** Dispatch a $-construct at `i`: simple_expansion, expansion,
	*  command_substitution, arithmetic_expansion, or ansi_c_string. Returns
	*  null for a bare `$` (including the `$` of a mid-literal $"…" — see
	*  parseLiteralPieces for the translated_string rule). */
	parseDollar(i, rangeEnd) {
		const next = this.source[i + 1];
		if (next === "(" && i + 1 < rangeEnd) {
			if (this.source[i + 2] === "(") return this.parseArithmeticExpansion(i, rangeEnd);
			return this.parseCommandSubstitution(i, rangeEnd);
		}
		if (next === "{" && i + 1 < rangeEnd) return this.parseExpansion(i, rangeEnd);
		if (next === "[" && i + 1 < rangeEnd) return this.parseBracketArithmetic(i, rangeEnd);
		if (next === "'" && i + 1 < rangeEnd) return this.parseAnsiCString(i, rangeEnd);
		if (next !== void 0 && /[\w]/.test(next)) {
			let j = i + 1;
			while (j < rangeEnd && /[\w]/.test(this.source[j])) j++;
			if (j === i + 2 && next === "0") return [this.frame("simple_expansion", i, j, [this.anon("$", i, i + 1), this.frame("special_variable_name", i + 1, j)]), j];
			return [this.frame("simple_expansion", i, j, [this.anon("$", i, i + 1), this.frame("variable_name", i + 1, j)]), j];
		}
		if (next !== void 0 && i + 1 < rangeEnd && SPECIAL_VARIABLE_CHARS.includes(next)) return [this.frame("simple_expansion", i, i + 2, [this.anon("$", i, i + 1), this.frame("special_variable_name", i + 1, i + 2)]), i + 2];
		return null;
	}
	/** ansi_c_string: $' … ' — one leaf node, \' is an escaped quote. */
	parseAnsiCString(i, rangeEnd) {
		let j = i + 2;
		let sinceTick = 0;
		while (j < rangeEnd) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[j];
			if (ch === "\\") {
				j += 2;
				continue;
			}
			if (ch === "'") return [this.frame("ansi_c_string", i, j + 1), j + 1];
			j++;
		}
		this.hasError = true;
		return [this.frame("ansi_c_string", i, rangeEnd), rangeEnd];
	}
	/**
	* expansion: ${ … } with optional prefix operators (! #), a variable_name
	* / special_variable_name / subscript, and an optional infix operator
	* whose value layout follows the reference:
	*   # ## % %%     removal — the pattern is a regex node (single-quoted
	*                   segments fold into it; double quotes stay strings)
	*   / // /# /%    replacement — regex pattern, optional `/` + literal
	*   ^ ^^ , ,,     case modification — optional regex
	*   @X            transformation — two anonymous operator nodes
	*   :             max length — arithmetic values around an optional `:`
	*   :- := :+ :? - = + ?   default/assign/… — a word/concatenation value
	*
	* Guarded by literalDepth directly (not only via parseLiteral): the
	* pattern → string → $ → expansion recursion cycle bypasses parseLiteral
	* and would otherwise overflow the stack on pathological nesting.
	*/
	parseExpansion(i, rangeEnd) {
		if (this.literalDepth >= 500) {
			this.hasError = true;
			const scan = this.scanBalanced(i + 1, rangeEnd, "{", "}");
			return [this.frame("ERROR", i, scan.end), scan.end];
		}
		this.literalDepth++;
		try {
			return this.parseExpansionInner(i, rangeEnd);
		} finally {
			this.literalDepth--;
		}
	}
	/**
	* Whether a ${a[…]} subscript index parses as an expression in the
	* reference (binary/unary/parenthesized) rather than as a plain literal:
	* true when the index contains a top-level arithmetic operator ADJACENT
	* TO WHITESPACE (`${a[1 + 2]}` — a fused `i+1` stays a word) or starts
	* with ++/-- (`${w[++counter]}`). Operators inside parens, brackets,
	* quotes and $-constructs do not count.
	*/
	isArithmeticSubscriptIndex(start, end) {
		if (this.source.startsWith("++", start) || this.source.startsWith("--", start)) return true;
		const isBlank = (ch) => ch === " " || ch === "	" || ch === "\r";
		let i = start;
		while (i < end) {
			const ch = this.source[i];
			if (ch === "\\") {
				i += 2;
				continue;
			}
			if (ch === "\"" || ch === "'" || ch === "`") {
				i++;
				continue;
			}
			if (ch === "$") {
				i = this.skipDollarConstruct(i, end);
				continue;
			}
			if (ch === "(") {
				i = this.scanBalanced(i, end, "(", ")").end;
				continue;
			}
			if (ch === "[") {
				i = this.scanBalanced(i, end, "[", "]").end;
				continue;
			}
			if ("+-*/%<>=!&|^~?,".includes(ch) && (isBlank(this.source[i - 1]) || isBlank(this.source[i + 1]))) return true;
			i++;
		}
		return false;
	}
	/** Rename variable_name leaves to word (the reference uses plain _literal
	*  operands — word, not variable_name — in subscript index expressions). */
	remapVariableNamesToWords(frame) {
		if (frame.type === "variable_name") frame.type = "word";
		for (const child of frame.children) this.remapVariableNamesToWords(child);
	}
	parseExpansionInner(i, rangeEnd) {
		const scan = this.scanBalanced(i + 1, rangeEnd, "{", "}");
		const close = scan.end;
		const terminated = scan.balanced;
		if (!terminated) this.hasError = true;
		const innerEnd = terminated ? close - 1 : close;
		const expansion = this.frame("expansion", i, close, [this.anon("${", i, i + 2)]);
		let j = i + 2;
		let bangPrefix = false;
		while (j < innerEnd && (this.source[j] === "#" || this.source[j] === "!")) {
			const after = this.source[j + 1];
			if (after === void 0 || j + 1 >= innerEnd || !/[\w@*#?$!-]/.test(after)) break;
			if (this.source[j] === "!") bangPrefix = true;
			this.addKid(expansion, this.anon(this.source[j], j, j + 1));
			j++;
		}
		let hasName = false;
		if (j < innerEnd && /[\w]/.test(this.source[j])) {
			let nameEnd = j;
			while (nameEnd < innerEnd && /[\w]/.test(this.source[nameEnd])) nameEnd++;
			const special = nameEnd === j + 1 && this.source[j] === "0";
			this.addKid(expansion, this.frame(special ? "special_variable_name" : "variable_name", j, nameEnd));
			j = nameEnd;
			hasName = true;
		} else if (j < innerEnd && (this.source[j] === "#" || this.source[j] === "!") && j + 1 === innerEnd) {
			this.addKid(expansion, this.anon(this.source[j], j, j + 1));
			j++;
		} else if (j < innerEnd && SPECIAL_VARIABLE_CHARS.includes(this.source[j])) {
			this.addKid(expansion, this.frame("special_variable_name", j, j + 1));
			j++;
			hasName = true;
		}
		if (j < innerEnd && this.source[j] === "[" && hasName) {
			const sub = this.scanBalanced(j, rangeEnd, "[", "]");
			const subEnd = sub.end;
			if (!sub.balanced) this.hasError = true;
			const indexEnd = sub.balanced ? subEnd - 1 : subEnd;
			const variable = expansion.children.pop();
			const subscript = this.frame("subscript", variable.start, subEnd, [variable, this.anon("[", j, j + 1)]);
			if (indexEnd > j + 1) {
				const indexText = this.text(j + 1, indexEnd);
				if (indexText === "*" || indexText === "@") this.addKid(subscript, this.parseLiteral(j + 1, indexEnd));
				else if (this.isArithmeticSubscriptIndex(j + 1, indexEnd)) {
					const st = this.newExprState(j + 1, indexEnd, "arith");
					const index = this.parseExpression(st, 0);
					if (index !== null) {
						this.remapVariableNamesToWords(index);
						this.addKid(subscript, index);
					}
					const leftover = this.exprLeftover(st);
					if (leftover !== null) this.addKid(subscript, leftover);
				} else this.addKid(subscript, this.parseLiteral(j + 1, indexEnd));
			} else this.hasError = true;
			if (sub.balanced) this.addKid(subscript, this.anon("]", subEnd - 1, subEnd));
			this.addKid(expansion, subscript);
			j = subEnd;
		}
		if (bangPrefix && j < innerEnd && (this.source[j] === "*" || this.source[j] === "@")) {
			this.addKid(expansion, this.anon(this.source[j], j, j + 1));
			j++;
		}
		if (j < innerEnd) j = this.parseExpansionInfix(expansion, j, innerEnd);
		if (terminated) this.addKid(expansion, this.anon("}", close - 1, close));
		return [expansion, close];
	}
	/** The infix part of an expansion (see parseExpansion). Returns the new
	*  scan position. */
	parseExpansionInfix(expansion, j, innerEnd) {
		const one = this.source[j];
		const two = this.source.slice(j, j + 2);
		if (two === "##" || two === "%%" || one === "#" || one === "%") {
			const operator = two === "##" || two === "%%" ? two : one;
			this.addKid(expansion, this.anon(operator, j, j + operator.length));
			return this.parseExpansionPattern(expansion, j + operator.length, innerEnd);
		}
		if (two === "//" || two === "/#" || two === "/%" || one === "/") {
			const operator = two === "//" || two === "/#" || two === "/%" ? two : one;
			this.addKid(expansion, this.anon(operator, j, j + operator.length));
			let pos = this.parseExpansionPattern(expansion, j + operator.length, innerEnd, "/");
			if (pos < innerEnd && this.source[pos] === "/") {
				this.addKid(expansion, this.anon("/", pos, pos + 1));
				pos++;
				if (pos < innerEnd) {
					for (const piece of this.parseExpansionValue(pos, innerEnd)) this.addKid(expansion, piece);
					pos = innerEnd;
				}
			}
			return pos;
		}
		if (two === "^^" || two === ",," || one === "^" || one === ",") {
			const operator = two === "^^" || two === ",," ? two : one;
			this.addKid(expansion, this.anon(operator, j, j + operator.length));
			return this.parseExpansionPattern(expansion, j + operator.length, innerEnd);
		}
		if (one === "@" && j + 1 < innerEnd) {
			this.addKid(expansion, this.anon("@", j, j + 1));
			this.addKid(expansion, this.anon(this.source[j + 1], j + 1, j + 2));
			return j + 2;
		}
		if (one === ":" && two !== ":-" && two !== ":=" && two !== ":+" && two !== ":?") {
			this.addKid(expansion, this.anon(":", j, j + 1));
			let pos = this.parseMaxLengthValue(expansion, j + 1, innerEnd);
			if (pos < innerEnd && this.source[pos] === ":") {
				this.addKid(expansion, this.anon(":", pos, pos + 1));
				pos = this.parseMaxLengthValue(expansion, pos + 1, innerEnd);
			}
			if (pos < innerEnd) {
				this.hasError = true;
				this.addKid(expansion, this.parseLiteral(pos, innerEnd));
				pos = innerEnd;
			}
			return pos;
		}
		for (const operator of [
			":-",
			":=",
			":+",
			":?",
			"-",
			"=",
			"+",
			"?"
		]) if (this.source.startsWith(operator, j) && j + operator.length <= innerEnd) {
			this.addKid(expansion, this.anon(operator, j, j + operator.length));
			const pos = j + operator.length;
			if (pos < innerEnd) for (const piece of this.parseExpansionValue(pos, innerEnd)) this.addKid(expansion, piece);
			return innerEnd;
		}
		this.hasError = true;
		this.addKid(expansion, this.parseLiteral(j, innerEnd));
		return innerEnd;
	}
	/** A removal/replacement pattern inside ${…}: regex chunks interleaved
	*  with string pieces. Rules from the reference scanner:
	*  - leading whitespace after the operator drops out of the tree when
	*    more pattern follows (${G%% *} → regex "*"); an all-whitespace
	*    pattern stays a regex (${B[0]# } → regex " ");
	*  - in the REPLACEMENT pattern (before the separator `/`), single-quoted
	*    segments fold INTO the surrounding regex chunk (${M/'N'X/O} →
	*    regex "'N'X"); in removal patterns (# ## % %% ^ ^ , ,,) they stay
	*    separate raw_string nodes, and double quotes always stay strings;
	*  - the replacement separator `/` ends the pattern even when escaped
	*    (a pattern ending in backslash-slash → regex keeps the backslash,
	*    then the `/` operator). */
	parseExpansionPattern(expansion, j, innerEnd, stop) {
		let pos = j;
		while (pos < innerEnd && (this.source[pos] === " " || this.source[pos] === "	" || this.source[pos] === "\r")) pos++;
		if (pos > j && (pos >= innerEnd || stop !== void 0 && this.source[pos] === stop)) {
			this.addKid(expansion, this.frame("regex", j, pos));
			return pos;
		}
		const mergeQuotes = stop === "/";
		while (pos < innerEnd) {
			this.budget.progress();
			const ch = this.source[pos];
			if (ch === "\"") {
				const [piece, next] = this.parseString(pos, innerEnd);
				this.addKid(expansion, piece);
				pos = next;
				continue;
			}
			if (ch === "'" && !mergeQuotes) {
				const close = skipSingleQuoted(this.source, this.budget, pos, innerEnd);
				this.addKid(expansion, this.frame("raw_string", pos, close));
				pos = close;
				continue;
			}
			let k = pos;
			let sinceTick = 0;
			while (k < innerEnd && this.source[k] !== "\"" && this.source[k] !== stop) {
				if (++sinceTick >= SCAN_TICK_INTERVAL) {
					this.budget.progress();
					sinceTick = 0;
				}
				const ck = this.source[k];
				if (ck === "'") {
					if (!mergeQuotes) break;
					k = skipSingleQuoted(this.source, this.budget, k, innerEnd);
					continue;
				}
				if (ck === "\\" && k + 1 < innerEnd) {
					if (stop !== void 0 && this.source[k + 1] === stop) {
						k++;
						break;
					}
					k += 2;
					continue;
				}
				k++;
			}
			if (k === pos) break;
			this.addKid(expansion, this.frame("regex", pos, k));
			pos = k;
		}
		return pos;
	}
	/** A default/assign value inside ${…} (`${v:-word}`), as a list of frames
	*  (usually one — the reference sometimes attaches the value as several
	*  direct children of the expansion). Layout rules from the reference:
	*  - a bare value is a word (never a number — `${v:-1}` is a word). An
	*    interior space splits it into word + word (the second keeps the
	*    leading space: `${v:-d e f}` → word "d" + word " e f"); trailing-only
	*    whitespace stays inside the single word (`${v:-) }` → word ") "), and
	*    a leading `? ` (Gentoo atom syntax) keeps the whole value as one word;
	*  - bare word pieces directly before a quote/construct are right-trimmed
	*    (`${v:-command '$1' x}` → word "command", raw_string, word " x") and
	*    a whitespace-only piece before a construct drops out entirely
	*    (`${2+ ${2}}` → just the expansion);
	*  - a command_substitution followed by a bare remainder attaches as two
	*    children without a concatenation wrapper. */
	parseExpansionValue(start, end) {
		const raw = this.text(start, end);
		if (!/["'$`\\]/.test(raw)) {
			if (this.source.startsWith("? ", start)) return [this.frame("word", start, end)];
			for (let k = start + 1; k < end; k++) {
				const ch = this.source[k];
				if (ch !== " " && ch !== "	" && ch !== "\r") continue;
				if (/[^ \t\r]/.test(this.source.slice(k + 1, end))) return [this.frame("concatenation", start, end, [this.frame("word", start, k), this.frame("word", k, end)])];
				break;
			}
			return [this.frame("word", start, end)];
		}
		const value = this.parseLiteral(start, end);
		const pieces = value.type === "concatenation" ? [...value.children] : [value];
		const trimmed = [];
		for (let p = 0; p < pieces.length; p++) {
			const piece = pieces[p];
			if (piece.type === "word" && p + 1 < pieces.length && this.source[piece.start] !== "(") {
				let newEnd = piece.end;
				while (newEnd > piece.start && (this.source[newEnd - 1] === " " || this.source[newEnd - 1] === "	" || this.source[newEnd - 1] === "\r")) newEnd--;
				if (newEnd === piece.start) continue;
				trimmed.push(newEnd === piece.end ? piece : this.frame("word", piece.start, newEnd));
			} else trimmed.push(piece);
		}
		if (trimmed.length === 2 && trimmed[0].type === "command_substitution") return trimmed;
		if (trimmed.length === 1) return trimmed;
		if (trimmed.length === 0) return [];
		return [this.frame("concatenation", start, end, trimmed)];
	}
	/** One arithmetic value of ${v:offset:length} (up to `:` or innerEnd). */
	parseMaxLengthValue(expansion, j, innerEnd) {
		let end = j;
		let sinceTick = 0;
		while (end < innerEnd && this.source[end] !== ":") {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[end];
			if (ch === "\\") {
				end += 2;
				continue;
			}
			if (ch === "$") {
				end = this.skipDollarConstruct(end, innerEnd);
				continue;
			}
			if (ch === "(") {
				end = this.scanBalanced(end, innerEnd, "(", ")").end;
				continue;
			}
			end++;
		}
		if (end > j) {
			const negative = /^\s*(-\d+)\s*$/.exec(this.text(j, end));
			if (negative !== null) {
				const start = j + this.text(j, end).indexOf("-");
				this.addKid(expansion, this.frame("number", start, start + negative[1].length));
				return end;
			}
			const st = this.newExprState(j, end, "arith");
			const value = this.parseExpression(st, 0);
			if (value !== null) this.addKid(expansion, value);
			const leftover = this.exprLeftover(st);
			if (leftover !== null) this.addKid(expansion, leftover);
		}
		return end;
	}
	/** Skip a $-construct without building nodes (max-length scanning). */
	skipDollarConstruct(i, end) {
		const next = this.source[i + 1];
		if (next === "(") return this.scanBalanced(i + 1, end, "(", ")").end;
		if (next === "{") return this.scanBalanced(i + 1, end, "{", "}").end;
		if (next !== void 0 && /[\w]/.test(next)) {
			let j = i + 1;
			while (j < end && /[\w]/.test(this.source[j])) j++;
			return j;
		}
		return i + 1 < end ? i + 2 : i + 1;
	}
	/** command_substitution: $( _statements ) — or the special $( redirect )
	*  form (`$(< file)`), which holds a bare file_redirect without the
	*  redirected_statement wrapper in the reference. The close-paren scan is
	*  case-aware (see scanBalancedStatements): a case_item pattern `)` must
	*  not close the substitution early. */
	parseCommandSubstitution(i, rangeEnd) {
		const scan = scanBalancedStatements(this.source, this.budget, i + 1, rangeEnd);
		const close = scan.end;
		if (!scan.balanced) this.hasError = true;
		const innerEnd = scan.balanced ? close - 1 : close;
		const substitution = this.frame("command_substitution", i, close, [this.anon("$(", i, i + 2)]);
		let children = this.parseScopedStatements(i + 2, innerEnd);
		if (children.length === 1 && children[0].type === "redirected_statement" && children[0].children.length > 0 && children[0].children.every((child) => child.type === "file_redirect" || child.type === "herestring_redirect")) children = children[0].children;
		for (const child of children) this.addKid(substitution, child);
		if (scan.balanced) this.addKid(substitution, this.anon(")", close - 1, close));
		return [substitution, close];
	}
	/** command_substitution: ` _statements ` (legacy backtick form). */
	parseBacktickSubstitution(i, rangeEnd) {
		const close = skipBacktick(this.source, this.budget, i, rangeEnd);
		const terminated = close > i + 1 && this.source[close - 1] === "`";
		if (!terminated) this.hasError = true;
		const innerEnd = terminated ? close - 1 : close;
		const substitution = this.frame("command_substitution", i, close, [this.anon("`", i, i + 1)]);
		if (innerEnd > i + 1) for (const child of this.parseScopedStatements(i + 1, innerEnd)) this.addKid(substitution, child);
		if (terminated) this.addKid(substitution, this.anon("`", close - 1, close));
		return [substitution, close];
	}
	/** process_substitution: ( <( | >( ) _statements ) — case-aware close
	*  scan, like command_substitution. */
	parseProcessSubstitution(i, rangeEnd) {
		const scan = scanBalancedStatements(this.source, this.budget, i + 1, rangeEnd);
		const close = scan.end;
		if (!scan.balanced) this.hasError = true;
		const innerEnd = scan.balanced ? close - 1 : close;
		const opener = this.source[i];
		const substitution = this.frame("process_substitution", i, close, [this.anon(`${opener}(`, i, i + 2)]);
		for (const child of this.parseScopedStatements(i + 2, innerEnd)) this.addKid(substitution, child);
		if (scan.balanced) this.addKid(substitution, this.anon(")", close - 1, close));
		return [substitution, close];
	}
	newExprState(start, end, mode) {
		return {
			pos: start,
			end,
			mode,
			lookahead: null,
			parenDepth: 0,
			expectOperator: false
		};
	}
	exprPeek(st) {
		st.lookahead ??= this.scanExprToken(st);
		return st.lookahead;
	}
	/** When unconsumed input remains in the expression state, wrap it in an
	*  ERROR node (covering the rest of the region, so no source text
	*  silently drops out of the tree) and flag the error. */
	exprLeftover(st) {
		const token = this.exprPeek(st);
		if (token.kind === "end") return null;
		this.hasError = true;
		return this.frame("ERROR", token.start, st.end);
	}
	exprNext(st) {
		const token = this.exprPeek(st);
		st.lookahead = null;
		return token;
	}
	/** arithmetic_expansion: $(( expr (, expr)* )) */
	parseArithmeticExpansion(i, rangeEnd) {
		const scan = this.scanBalanced(i + 1, rangeEnd, "(", ")");
		const close = scan.end;
		const closed = scan.balanced && close - 2 >= i + 3 && this.source[close - 2] === ")";
		if (!closed) this.hasError = true;
		const innerStart = Math.min(i + 3, close);
		const innerEnd = closed ? close - 2 : close;
		const expansion = this.frame("arithmetic_expansion", i, close, [this.anon("$((", i, innerStart)]);
		this.addArithmeticChildren(expansion, innerStart, innerEnd);
		if (closed) this.addKid(expansion, this.anon("))", innerEnd, close));
		return [expansion, close];
	}
	/** arithmetic_expansion without the `$`: (( expr )) at word position. */
	parseParenArithmetic(i, rangeEnd) {
		const scan = this.scanBalanced(i, rangeEnd, "(", ")");
		const close = scan.end;
		const closed = scan.balanced && close - 2 >= i + 2 && this.source[close - 2] === ")";
		if (!closed) this.hasError = true;
		const innerStart = Math.min(i + 2, close);
		const innerEnd = closed ? close - 2 : close;
		const expansion = this.frame("arithmetic_expansion", i, close, [this.anon("((", i, innerStart)]);
		this.addArithmeticChildren(expansion, innerStart, innerEnd);
		if (closed) this.addKid(expansion, this.anon("))", innerEnd, close));
		return [expansion, close];
	}
	/** arithmetic_expansion: $[ expr ] (legacy form). */
	parseBracketArithmetic(i, rangeEnd) {
		const scan = this.scanBalanced(i + 1, rangeEnd, "[", "]");
		const close = scan.end;
		if (!scan.balanced) this.hasError = true;
		const innerEnd = scan.balanced ? close - 1 : close;
		const expansion = this.frame("arithmetic_expansion", i, close, [this.anon("$[", i, i + 2)]);
		this.addArithmeticChildren(expansion, i + 2, innerEnd);
		if (scan.balanced) this.addKid(expansion, this.anon("]", close - 1, close));
		return [expansion, close];
	}
	/** The comma-separated expression list inside an arithmetic_expansion. */
	addArithmeticChildren(expansion, start, end) {
		const st = this.newExprState(start, end, "arith");
		for (;;) {
			const expression = this.parseExpression(st, 0);
			if (expression !== null) this.addKid(expansion, expression);
			const token = this.exprPeek(st);
			if (token.kind === "op" && token.text === ",") {
				this.exprNext(st);
				this.addKid(expansion, this.anon(",", token.start, token.end));
				continue;
			}
			break;
		}
		const leftover = this.exprLeftover(st);
		if (leftover !== null) this.addKid(expansion, leftover);
	}
	/**
	* Pratt parser for arithmetic / c-style-for / test expressions. Mirrors
	* grammar.js: left-associative binaries parse their right side at
	* level+1, `**` is right-associative only in test mode (left in
	* arithmetic), prefix -/+/~/! take their operand at level 11 (so
	* `-x + ~y` is -(x + ~y)) and prefix ++/-- at level 17, postfix ++/-- sit
	* at level 18, ternary at level 2.
	*/
	parseExpression(st, minPrecedence) {
		let left;
		const head = this.exprPeek(st);
		if (head.kind === "op" && (head.text === ";" || head.text === ",")) return null;
		if (head.kind === "op" && (head.text === "++" || head.text === "--")) {
			this.exprNext(st);
			const kids = [this.anon(head.text, head.start, head.end)];
			const operand = this.parseExpression(st, PREC_PREFIX);
			if (operand === null) this.hasError = true;
			else kids.push(operand);
			left = this.frame("unary_expression", head.start, this.endOf(kids, head.end), kids);
		} else if (head.kind === "op" && (head.text === "!" || head.text === "~" || head.text === "+" || head.text === "-")) {
			this.exprNext(st);
			const kids = [this.anon(head.text, head.start, head.end)];
			const operand = this.parseExpression(st, PREC_UNARY);
			if (operand === null) this.hasError = true;
			else kids.push(operand);
			left = this.frame("unary_expression", head.start, this.endOf(kids, head.end), kids);
		} else if (head.kind === "testop") {
			this.exprNext(st);
			const after = this.exprPeek(st);
			if (after.kind === "end" || after.kind === "rparen" || after.kind === "op" && (after.text === "=" || after.text === "==" || after.text === "!=" || after.text === "=~" || after.text === "&&" || after.text === "||")) left = this.frame("word", head.start, head.end);
			else {
				const kids = [this.frame("test_operator", head.start, head.end)];
				const operand = this.parseExpression(st, PREC_TEST);
				if (operand === null) this.hasError = true;
				else kids.push(operand);
				left = this.frame("unary_expression", head.start, this.endOf(kids, head.end), kids);
			}
		} else left = this.parseExprPrimary(st);
		if (left === null) return null;
		st.expectOperator = true;
		for (;;) {
			const token = this.exprPeek(st);
			if (token.kind === "op" && (token.text === "++" || token.text === "--") && PREC_POSTFIX >= minPrecedence) {
				this.exprNext(st);
				left = this.frame("postfix_expression", left.start, token.end, [left, this.anon(token.text, token.start, token.end)]);
				continue;
			}
			if (token.kind === "op" && token.text === "?" && PREC_TERNARY >= minPrecedence) {
				this.exprNext(st);
				st.expectOperator = false;
				const kids = [left, this.anon("?", token.start, token.end)];
				const consequence = this.parseExpression(st, 0);
				if (consequence === null) this.hasError = true;
				else kids.push(consequence);
				const colon = this.exprPeek(st);
				if (colon.kind === "op" && colon.text === ":") {
					this.exprNext(st);
					st.expectOperator = false;
					kids.push(this.anon(":", colon.start, colon.end));
				} else this.hasError = true;
				const alternative = this.parseExpression(st, PREC_TERNARY + 1);
				if (alternative === null) this.hasError = true;
				else kids.push(alternative);
				left = this.frame("ternary_expression", left.start, this.endOf(kids, token.end), kids);
				st.expectOperator = true;
				continue;
			}
			const precedence = token.kind === "testop" ? PREC_TEST : token.kind === "op" ? EXPRESSION_PRECEDENCE[token.text] : void 0;
			if (precedence === void 0 || precedence < minPrecedence) break;
			this.exprNext(st);
			st.expectOperator = false;
			if (st.mode === "test" && token.kind === "op" && token.text === "=~") {
				const right = this.parseTestRegex(st);
				const kids = [left, this.anon("=~", token.start, token.end)];
				if (right === null) this.hasError = true;
				else kids.push(...right);
				left = this.frame("binary_expression", left.start, this.endOf(kids, token.end), kids);
				st.expectOperator = true;
				continue;
			}
			const rightPrecedence = token.text === "**" && st.mode === "test" ? precedence : precedence + 1;
			let right;
			if (st.mode === "test" && (token.text === "==" || token.text === "!=")) {
				const pattern = this.tryParseTestPattern(st);
				if (pattern !== null) {
					const kids = [
						left,
						this.anon(token.text, token.start, token.end),
						...pattern.frames
					];
					left = this.frame("binary_expression", left.start, pattern.end, kids);
					st.expectOperator = true;
					continue;
				}
			}
			right = this.parseExpression(st, rightPrecedence);
			if (right === null) this.hasError = true;
			else if (st.mode === "test" && token.kind === "op") right = this.convertTestRightSide(token.text, right, st);
			const operator = token.kind === "testop" ? this.frame("test_operator", token.start, token.end) : this.anon(token.text, token.start, token.end);
			const kids = right === null ? [left, operator] : [
				left,
				operator,
				right
			];
			left = this.frame("binary_expression", left.start, this.endOf(kids, token.end), kids);
			st.expectOperator = true;
		}
		return left;
	}
	parseExprPrimary(st) {
		const token = this.exprPeek(st);
		switch (token.kind) {
			case "end":
			case "rparen": return null;
			case "number":
				this.exprNext(st);
				return this.frame("number", token.start, token.end);
			case "ident":
				this.exprNext(st);
				if (st.mode === "c") {
					const next = this.exprPeek(st);
					if (next.kind === "op" && next.text === "=") {
						this.exprNext(st);
						const kids = [this.frame("variable_name", token.start, token.end), this.anon("=", next.start, next.end)];
						const value = this.parseExpression(st, 0);
						if (value === null) this.hasError = true;
						else kids.push(value);
						return this.frame("variable_assignment", token.start, this.endOf(kids, next.end), kids);
					}
					return this.frame("word", token.start, token.end);
				}
				return this.frame("variable_name", token.start, token.end);
			case "word":
				this.exprNext(st);
				if (st.mode === "test" && /^-\d+$/.test(token.text)) return this.frame("unary_expression", token.start, token.end, [this.anon("-", token.start, token.start + 1), this.frame("number", token.start + 1, token.end)]);
				return this.parseLiteral(token.start, token.end);
			case "subst":
			case "string":
				this.exprNext(st);
				return token.frame;
			case "lparen": {
				this.exprNext(st);
				if (this.exprDepth >= 500) {
					this.hasError = true;
					st.pos = st.end;
					st.lookahead = null;
					return this.frame("ERROR", token.start, st.end);
				}
				this.exprDepth++;
				st.parenDepth++;
				const kids = [this.anon("(", token.start, token.end)];
				const inner = this.parseExpression(st, 0);
				if (inner !== null) kids.push(inner);
				if (st.mode === "c") for (;;) {
					const comma = this.exprPeek(st);
					if (comma.kind !== "op" || comma.text !== ",") break;
					this.exprNext(st);
					kids.push(this.anon(",", comma.start, comma.end));
					const next = this.parseExpression(st, 0);
					if (next === null) {
						this.hasError = true;
						break;
					}
					kids.push(next);
				}
				let end = this.endOf(kids, token.end);
				const close = this.exprPeek(st);
				if (close.kind === "rparen") {
					this.exprNext(st);
					kids.push(this.anon(")", close.start, close.end));
					end = close.end;
				} else this.hasError = true;
				st.parenDepth--;
				this.exprDepth--;
				return this.frame("parenthesized_expression", token.start, end, kids);
			}
			case "op":
			case "testop":
			case "unknown":
				this.exprNext(st);
				this.hasError = true;
				return this.frame("ERROR", token.start, token.end);
		}
	}
	/** The right side of `=~` in a test command, as a list of frames. Quote
	*  rules from the reference scanner: a regex STARTING with a single quote
	*  folds the quoted segments into the regex token (`' boop '(.*)$` is one
	*  regex) unless the whole thing is just a quoted string plus plain word
	*  characters (`'a'b` → raw_string + word); a quote appearing mid-run
	*  makes the whole thing a plain concatenation (`a'b'c`). Whitespace
	*  inside (…) stays inside the regex token. */
	parseTestRegex(st) {
		let i = st.pos;
		while (i < st.end && (this.source[i] === " " || this.source[i] === "	" || this.source[i] === "\r")) i++;
		st.pos = i;
		st.lookahead = null;
		if (i >= st.end) return null;
		const ch = this.source[i];
		if (ch === "\"") {
			const [piece, next] = this.parseString(i, st.end);
			st.pos = next;
			return [piece];
		}
		if (ch === "$") {
			const operand = this.parseExpression(st, PREC_TEST + 1);
			return operand === null ? null : [operand];
		}
		let j = i;
		let inQuote = false;
		let hasQuote = false;
		let parenDepth = 0;
		let sinceTick = 0;
		while (j < st.end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const c = this.source[j];
			if (!inQuote && parenDepth === 0 && (c === " " || c === "	" || c === "\r" || c === "\n")) break;
			if (c === "'") {
				hasQuote = true;
				inQuote = !inQuote;
				j++;
				continue;
			}
			if (c === "\\") {
				j += 2;
				continue;
			}
			if (!inQuote) {
				if (c === "(") parenDepth++;
				else if (c === ")") {
					if (parenDepth === 0) break;
					parenDepth--;
				}
			}
			j++;
		}
		st.pos = j;
		if (ch === "'") {
			if (/^'[^']*'\w*$/.test(this.text(i, j))) return [this.parseLiteral(i, j)];
			return [this.frame("regex", i, j)];
		}
		if (hasQuote) return [this.parseLiteral(i, j)];
		return [this.frame("regex", i, j)];
	}
	/**
	* Pattern-shaped right side of ==/!= in a test command (the grammar's
	* _extglob_blob). Handles what a plain expression parse cannot:
	*  - a whole extglob group pattern (+(a|b), X/@(default).vim with X a
	*    glob, *([0-9])([0-9])) as ONE extglob_pattern, when the scanner's
	*    first/second character rules accept it;
	*  - glob text mixed with one quote/expansion (*${var2}*, *"7f 4c"*),
	*    split into extglob_pattern pieces around the construct.
	* Returns null (no state touched) for plain operands — those go through
	* the normal expression parse plus convertTestRightSide.
	*/
	tryParseTestPattern(st) {
		let i = st.pos;
		while (i < st.end && (this.source[i] === " " || this.source[i] === "	" || this.source[i] === "\r")) i++;
		if (i >= st.end) return null;
		let depth = 0;
		let j = i;
		let sawGroup = false;
		let sawConstruct = false;
		while (j < st.end) {
			const ch = this.source[j];
			if (ch === "\\") {
				j += 2;
				continue;
			}
			if (ch === "\"") {
				sawConstruct = true;
				j = skipDoubleQuoted(this.source, this.budget, j, st.end);
				continue;
			}
			if (ch === "'") {
				sawConstruct = true;
				j = skipSingleQuoted(this.source, this.budget, j, st.end);
				continue;
			}
			if (ch === "`") {
				sawConstruct = true;
				j = skipBacktick(this.source, this.budget, j, st.end);
				continue;
			}
			if (ch === "$") {
				sawConstruct = true;
				j = skipDollar(this.source, this.budget, j, st.end);
				continue;
			}
			if ((ch === "?" || ch === "*" || ch === "+" || ch === "@" || ch === "!") && this.source[j + 1] === "(") sawGroup = true;
			if (ch === "(") {
				depth++;
				j++;
				continue;
			}
			if (ch === ")") {
				if (depth > 0) {
					depth--;
					j++;
					continue;
				}
				break;
			}
			if (depth === 0 && (ch === " " || ch === "	" || ch === "\r" || ch === "\n")) break;
			j++;
		}
		const hasGroup = sawGroup;
		const hasConstruct = sawConstruct;
		if (hasGroup && !hasConstruct) {
			if (!this.extglobGroupAccepted(i, j)) return null;
			st.pos = j;
			st.lookahead = null;
			return {
				frames: [this.frame("extglob_pattern", i, j)],
				end: j
			};
		}
		if (!hasConstruct) return null;
		const pieces = this.parseExtglobBlob(i, j, hasGroup ? (s, e) => this.extglobGroupAccepted(s, e) : void 0);
		if (pieces === null) return null;
		st.pos = j;
		st.lookahead = null;
		return {
			frames: pieces,
			end: j
		};
	}
	/** Reference-shaped right-hand sides for test comparisons:
	*  - after `=`, a bare word is a regex when it contains a glob character
	*    or `=` — but only outside parentheses (`[[ a = b*c ]]` → regex,
	*    `[[ a = b=c ]]` → regex, `[[ ( $a = x* ) ]]` → word);
	*  - after `==`/`!=`, a bare word follows the scanner.c extglob_pattern
	*    rule — see isTestExtglob.
	*  The right side may arrive as a concatenation of word/number fragments
	*  (the lexer splits [ ] into their own pieces, so `[0-9]*` is not one
	*  word); bare fragment runs are judged — and converted — as a whole. */
	convertTestRightSide(operator, right, st) {
		if (right.type !== "word" && !(right.type === "concatenation" && this.isBarePieces(right))) return right;
		const text = this.text(right.start, right.end);
		if (operator === "=" && st.parenDepth === 0 && /[*?[\]=]/.test(text)) return this.frame("regex", right.start, right.end);
		if ((operator === "==" || operator === "!=") && this.isTestExtglob(right)) return this.frame("extglob_pattern", right.start, right.end);
		return right;
	}
	/** True when a concatenation consists only of word/number fragments, so
	*  it can be treated as one bare word in test comparisons. */
	isBarePieces(frame) {
		return frame.children.every((child) => child.type === "word" || child.type === "number");
	}
	/**
	* The extglob_pattern scan rule from tree-sitter-bash's scanner.c
	* (the `extglob_pattern:` label), reduced to what a bare test word can
	* reach (test words never contain blanks, quotes, `$`, `|` or parens):
	*   - the first character must be a letter or one of `?*+@!-)\.[`;
	*   - a leading `-letter` is just a word (`[[ $a == -foo ]]` → word);
	*   - a single character becomes a glob only when directly followed by
	*     whitespace (`[[ $a == b ]]` → glob, `[[ (a == b) ]]` → word);
	*   - a `-letters` second run followed by `)`, `\` or `.` stays a word;
	*   - otherwise the second character must be alphanumeric or one of
	*     `[?/\_*` (skipped when the word starts with `[`), and the word is
	*     a glob iff any character is neither a letter nor `.` — escapes
	*     count only the character after the backslash when it is not a
	*     space/quote (`foo\ bar` → word, `b\*c` → glob).
	*/
	isTestExtglob(right) {
		const text = this.text(right.start, right.end);
		const nextChar = this.source[right.end];
		const isSpace = (ch) => ch === " " || ch === "	" || ch === "\r";
		const isAlpha = (ch) => /[A-Za-z]/.test(ch);
		const isAlnum = (ch) => /[A-Za-z0-9]/.test(ch);
		const c0 = text[0];
		if (!isAlpha(c0) && !"?*+@!-)\\.[".includes(c0)) return false;
		let sawNonAlphaDot = !isAlpha(c0);
		let i = 1;
		if (i >= text.length) {
			if (isSpace(nextChar) || nextChar === "|") return true;
			if ((c0 === ")" || c0 === "*") && nextChar === ")" && isSpace(this.source[right.end + 1])) return sawNonAlphaDot;
			return false;
		}
		if (c0 === "-" && isAlpha(text[i])) return false;
		if (text[i] === "-") {
			i++;
			while (i < text.length && isAlnum(text[i])) i++;
			const after = i < text.length ? text[i] : nextChar;
			if (after === ")" || after === "\\" || after === ".") return false;
			if (i >= text.length) return true;
		}
		if (c0 !== "[" && !isAlnum(text[i]) && !"[?/\\_*".includes(text[i])) return false;
		for (; i < text.length; i++) {
			const ch = text[i];
			if (ch === "\\") {
				const after = text[i + 1];
				if (after === " " || after === "	" || after === "\r" || after === "\"") i++;
				continue;
			}
			if (!isAlpha(ch) && ch !== ".") sawNonAlphaDot = true;
		}
		return sawNonAlphaDot;
	}
	/** Character-level tokenizer for the expression engine over [st.pos,
	*  st.end). Produces one token per call and advances st.pos. */
	scanExprToken(st) {
		const end = st.end;
		let i = st.pos;
		let sinceTick = 0;
		for (;;) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			if (i >= end) break;
			const ch = this.source[i];
			if (ch === " " || ch === "	" || ch === "\r" || ch === "\n") {
				i++;
				continue;
			}
			if (ch === "\\" && this.source[i + 1] === "\n") {
				i += 2;
				continue;
			}
			break;
		}
		st.pos = i;
		if (i >= end) return {
			kind: "end",
			start: i,
			end: i,
			text: ""
		};
		const ch = this.source[i];
		if (st.mode === "test") return this.scanTestToken(st, i, ch);
		if (ch >= "0" && ch <= "9") {
			let j = i;
			if (ch === "0" && (this.source[i + 1] === "x" || this.source[i + 1] === "X")) {
				j = i + 2;
				while (j < end && /[0-9a-fA-F]/.test(this.source[j])) j++;
			} else {
				while (j < end && this.source[j] >= "0" && this.source[j] <= "9") j++;
				if (this.source[j] === "#") {
					j++;
					while (j < end && /[0-9A-Za-z@_]/.test(this.source[j])) j++;
				}
			}
			st.pos = j;
			return {
				kind: "number",
				start: i,
				end: j,
				text: this.text(i, j)
			};
		}
		if (/[A-Za-z_]/.test(ch)) {
			let j = i + 1;
			while (j < end && /\w/.test(this.source[j])) j++;
			if (this.source[j] === "[" && j < end) {
				const sub = this.scanBalanced(j, end, "[", "]");
				if (!sub.balanced) this.hasError = true;
				const indexEnd = sub.balanced ? sub.end - 1 : sub.end;
				const kids = [this.frame("variable_name", i, j), this.anon("[", j, j + 1)];
				if (indexEnd > j + 1) kids.push(this.parseLiteral(j + 1, indexEnd));
				else this.hasError = true;
				if (sub.balanced) kids.push(this.anon("]", sub.end - 1, sub.end));
				st.pos = sub.end;
				return {
					kind: "subst",
					start: i,
					end: sub.end,
					text: this.text(i, sub.end),
					frame: this.frame("subscript", i, sub.end, kids)
				};
			}
			st.pos = j;
			return {
				kind: "ident",
				start: i,
				end: j,
				text: this.text(i, j)
			};
		}
		if (ch === "$") {
			const dollar = this.parseDollar(i, end);
			if (dollar !== null) {
				st.pos = dollar[1];
				return {
					kind: "subst",
					start: i,
					end: dollar[1],
					text: this.text(i, dollar[1]),
					frame: dollar[0]
				};
			}
			this.hasError = true;
			st.pos = i + 1;
			return {
				kind: "subst",
				start: i,
				end: i + 1,
				text: "$",
				frame: this.frame("ERROR", i, i + 1)
			};
		}
		if (ch === "\"") {
			const [piece, next] = this.parseString(i, end);
			st.pos = next;
			return {
				kind: "string",
				start: i,
				end: next,
				text: this.text(i, next),
				frame: piece
			};
		}
		if (ch === "`") {
			const [piece, next] = this.parseBacktickSubstitution(i, end);
			st.pos = next;
			return {
				kind: "subst",
				start: i,
				end: next,
				text: this.text(i, next),
				frame: piece
			};
		}
		if (ch === "(") {
			st.pos = i + 1;
			return {
				kind: "lparen",
				start: i,
				end: i + 1,
				text: "("
			};
		}
		if (ch === ")") {
			st.pos = i + 1;
			return {
				kind: "rparen",
				start: i,
				end: i + 1,
				text: ")"
			};
		}
		for (const operator of EXPRESSION_OPERATORS) if (i + operator.length <= end && this.source.startsWith(operator, i)) {
			st.pos = i + operator.length;
			return {
				kind: "op",
				start: i,
				end: st.pos,
				text: operator
			};
		}
		st.pos = i + 1;
		return {
			kind: "unknown",
			start: i,
			end: i + 1,
			text: ch
		};
	}
	/** Tokenizer for test-command expressions ([[ … ]] / [ … ]). Words stop
	*  at whitespace and ( ) < > & | only — `=` and `!` are word characters
	*  unless they start a token (`a=b` is one word in the reference, while
	*  spaced `=`/`==`/`!=`/`=~` are operators). */
	scanTestToken(st, i, ch) {
		const end = st.end;
		if (ch === "(") {
			if (this.source[i + 1] === "(") {
				const scan = this.scanBalanced(i, end, "(", ")");
				if (scan.balanced && scan.end - 2 > i + 1 && this.source[scan.end - 2] === ")") {
					const [piece, next] = this.parseParenArithmetic(i, end);
					st.pos = next;
					return {
						kind: "subst",
						start: i,
						end: next,
						text: this.text(i, next),
						frame: piece
					};
				}
			}
			st.pos = i + 1;
			return {
				kind: "lparen",
				start: i,
				end: i + 1,
				text: "("
			};
		}
		if (ch === ")") {
			st.pos = i + 1;
			return {
				kind: "rparen",
				start: i,
				end: i + 1,
				text: ")"
			};
		}
		if (ch === "&" && this.source[i + 1] === "&") {
			st.pos = i + 2;
			return {
				kind: "op",
				start: i,
				end: i + 2,
				text: "&&"
			};
		}
		if (ch === "|" && this.source[i + 1] === "|") {
			st.pos = i + 2;
			return {
				kind: "op",
				start: i,
				end: i + 2,
				text: "||"
			};
		}
		if (ch === "<" || ch === ">") {
			const wide = this.source[i + 1] === "=" ? 2 : 1;
			st.pos = i + wide;
			return {
				kind: "op",
				start: i,
				end: i + wide,
				text: this.text(i, i + wide)
			};
		}
		if (ch === "!" || ch === "=") {
			if (st.expectOperator) {
				const two = this.source.slice(i, i + 2);
				const wide = two === "==" || two === "=~" || two === "!=" ? 2 : 1;
				st.pos = i + wide;
				return {
					kind: "op",
					start: i,
					end: i + wide,
					text: this.text(i, i + wide)
				};
			}
			const after = this.source[i + 1];
			if (ch === "!" && (after === void 0 || after === " " || after === "	" || after === "\r" || i + 1 >= end)) {
				st.pos = i + 1;
				return {
					kind: "op",
					start: i,
					end: i + 1,
					text: "!"
				};
			}
		}
		if (ch === "-" && /[A-Za-z]/.test(this.source[i + 1] ?? "")) {
			let j = i + 1;
			while (j < end && /[A-Za-z]/.test(this.source[j])) j++;
			const after = this.source[j];
			if (j < end && (after === " " || after === "	" || after === "\r")) {
				let k = j;
				while (k < end && (this.source[k] === " " || this.source[k] === "	" || this.source[k] === "\r")) k++;
				const next = this.source[k];
				if (k < end && next !== "=" && next !== "]" && next !== "&" && next !== "|" && next !== ")") {
					st.pos = j;
					return {
						kind: "testop",
						start: i,
						end: j,
						text: this.text(i, j)
					};
				}
			}
		}
		let j = i;
		let sinceTick = 0;
		while (j < end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const c = this.source[j];
			if (c === " " || c === "	" || c === "\r" || c === "\n") break;
			if (c === "(" || c === ")" || c === "<" || c === ">" || c === "&" || c === "|") break;
			if (c === "\"") {
				j = skipDoubleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (c === "'") {
				j = skipSingleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (c === "`") {
				j = skipBacktick(this.source, this.budget, j, end);
				continue;
			}
			if (c === "$") {
				j = this.skipDollarConstruct(j, end);
				continue;
			}
			if (c === "\\") {
				j += 2;
				continue;
			}
			j++;
		}
		if (j === i) j++;
		st.pos = j;
		if (j === i + 1 && (ch === "+" || ch === "*" || ch === "/" || ch === "%")) return {
			kind: "op",
			start: i,
			end: j,
			text: ch
		};
		return {
			kind: "word",
			start: i,
			end: j,
			text: this.text(i, j)
		};
	}
	/**
	* test_command in the `(( expression ))` form — only reached for
	* statement-position `((word++…))` / `((word--…))` (see PAREN_TEST_RE);
	* every other `((…))` is an arithmetic_expansion. The header arrived as
	* one word token (see the lexer), so no repositioning is needed.
	*/
	parseParenTestCommand() {
		const token = this.lexer.next();
		const closed = token.end - token.start >= 4 && this.source[token.end - 2] === ")" && this.source[token.end - 1] === ")";
		if (!closed) this.hasError = true;
		const kids = [this.anon("((", token.start, token.start + 2)];
		const innerEnd = closed ? token.end - 2 : token.end;
		if (innerEnd > token.start + 2) {
			const st = this.newExprState(token.start + 2, innerEnd, "test");
			const expression = this.parseExpression(st, 0);
			if (expression !== null) kids.push(expression);
			const leftover = this.exprLeftover(st);
			if (leftover !== null) kids.push(leftover);
		}
		if (closed) kids.push(this.anon("))", token.end - 2, token.end));
		return this.frame("test_command", token.start, this.endOf(kids, token.end), kids);
	}
	/**
	* test_command: `[[ expression ]]` or `[ expression ]`. The peeked token
	* is the single-character word `[`; `[[` is detected by the adjacent
	* second `[` in the source. The expression range is scanned
	* character-wise (quote/substitution aware) up to the closer or the end
	* of the line, parsed by the expression engine in test mode, and the main
	* lexer is then repositioned past the closer.
	*/
	parseTestCommand() {
		const openToken = this.lexer.next();
		const double = this.source[openToken.end] === "[";
		const opener = double ? "[[" : "[";
		const closer = double ? "]]" : "]";
		const exprStart = openToken.end + (double ? 1 : 0);
		const kids = [this.anon(opener, openToken.start, exprStart)];
		const scan = this.scanTestCloser(exprStart, double);
		if (!double && scan.closerStart > exprStart && this.rangeHasTopLevelRedirect(exprStart, scan.closerStart)) {
			const statements = this.parseScopedStatements(exprStart, scan.closerStart);
			kids.push(...statements);
			let end = scan.closerStart;
			if (scan.found) {
				kids.push(this.anon(closer, scan.closerStart, scan.afterCloser));
				end = scan.afterCloser;
			} else this.hasError = true;
			this.lexer.reposition(end);
			return this.frame("test_command", openToken.start, end, kids);
		}
		if (scan.closerStart > exprStart) {
			const st = this.newExprState(exprStart, scan.closerStart, "test");
			const expression = this.parseExpression(st, 0);
			if (expression !== null) kids.push(expression);
			const leftover = this.exprLeftover(st);
			if (leftover !== null) kids.push(leftover);
		}
		let end = scan.closerStart;
		if (scan.found) {
			if (double && kids.length === 1) {
				this.hasError = true;
				kids.push(this.frame("concatenation", scan.closerStart, scan.afterCloser, [this.frame("word", scan.closerStart, scan.closerStart + 1), this.frame("word", scan.closerStart + 1, scan.afterCloser)]));
				kids.push(this.anon(closer, scan.afterCloser, scan.afterCloser));
			} else kids.push(this.anon(closer, scan.closerStart, scan.afterCloser));
			end = scan.afterCloser;
		} else {
			this.hasError = true;
			let closeAt = scan.closerStart;
			while (closeAt > exprStart && (this.source[closeAt - 1] === " " || this.source[closeAt - 1] === "	" || this.source[closeAt - 1] === "\r")) closeAt--;
			kids.push(this.anon(closer, closeAt, closeAt));
			end = closeAt;
		}
		this.lexer.reposition(end);
		return this.frame("test_command", openToken.start, end, kids);
	}
	/** Whether [start, end) contains a top-level redirect operator (`<`/`>`
	*  outside quotes, substitutions and `<(`/`>(`). Used to recognize the
	*  redirected-statement form of a single-bracket test command. */
	rangeHasTopLevelRedirect(start, end) {
		let j = start;
		let sinceTick = 0;
		while (j < end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[j];
			if (ch === "\\") {
				j += 2;
				continue;
			}
			if (ch === "\"") {
				j = skipDoubleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "'") {
				j = skipSingleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "`") {
				j = skipBacktick(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "$") {
				j = this.skipDollarConstruct(j, end);
				continue;
			}
			if ((ch === "<" || ch === ">") && this.source[j + 1] !== "(") return true;
			j++;
		}
		return false;
	}
	/** Find the closer of a test command, skipping quotes and substitutions.
	*  Bounded by the end of the line and the lexer's range. */
	scanTestCloser(start, double) {
		const end = this.lexer.rangeEnd;
		let j = start;
		let sinceTick = 0;
		while (j < end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[j];
			if (ch === "\n") break;
			if (ch === "\\") {
				j += 2;
				continue;
			}
			if (ch === "\"") {
				j = skipDoubleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "'") {
				j = skipSingleQuoted(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "`") {
				j = skipBacktick(this.source, this.budget, j, end);
				continue;
			}
			if (ch === "$") {
				j = this.skipDollarConstruct(j, end);
				continue;
			}
			if ((ch === "<" || ch === ">") && this.source[j + 1] === "(") {
				j = this.scanBalanced(j + 1, end, "(", ")").end;
				continue;
			}
			if (ch === "]") if (double) {
				if (this.source[j + 1] === "]") return {
					closerStart: j,
					afterCloser: j + 2,
					found: true
				};
			} else return {
				closerStart: j,
				afterCloser: j + 1,
				found: true
			};
			j++;
		}
		return {
			closerStart: j,
			afterCloser: j,
			found: false
		};
	}
	/** heredoc_body content: heredoc_content chunks interleaved with
	*  expansions and command substitutions (unquoted delimiters only).
	*  Unlike tree-sitter-bash's scanner, every plain chunk — including the
	*  leading one — becomes a heredoc_content node. */
	parseHeredocContent(start, end) {
		const pieces = [];
		let chunkStart = start;
		let i = start;
		const flush = (upto) => {
			if (upto > chunkStart) pieces.push(this.frame("heredoc_content", chunkStart, upto));
		};
		let sinceTick = 0;
		while (i < end) {
			if (++sinceTick >= SCAN_TICK_INTERVAL) {
				this.budget.progress();
				sinceTick = 0;
			}
			const ch = this.source[i];
			if (ch === "\\") {
				i += 2;
				continue;
			}
			if (ch === "$") {
				if (this.source[i + 1] === "'") {
					i++;
					continue;
				}
				const dollar = this.parseDollar(i, end);
				if (dollar !== null) {
					flush(i);
					pieces.push(dollar[0]);
					i = dollar[1];
					chunkStart = i;
					continue;
				}
				i++;
				continue;
			}
			if (ch === "`") {
				flush(i);
				const [piece, next] = this.parseBacktickSubstitution(i, end);
				pieces.push(piece);
				i = next;
				chunkStart = i;
				continue;
			}
			i++;
		}
		flush(end);
		return pieces;
	}
	/** Balanced-scan wrapper returning whether the close was actually found. */
	scanBalanced(i, end, open, close) {
		return scanBalanced(this.source, this.budget, i, end, open, close);
	}
};
/**
* Convert a finished frame tree into SyntaxNodeBuilders. Iterative
* (explicit stack) so deep trees cannot overflow the call stack; node
* creation here is not budget-ticked because every frame already ticked the
* budget when it was created (one frame ↔ one node).
*/
function materialize(root, source) {
	const nodes = /* @__PURE__ */ new Map();
	const order = [];
	const stack = [root];
	while (stack.length > 0) {
		const frame = stack.pop();
		order.push(frame);
		for (const child of frame.children) stack.push(child);
	}
	for (const frame of order) nodes.set(frame, new SyntaxNodeBuilder({
		type: frame.type,
		source,
		startIndex: frame.start,
		endIndex: frame.end,
		isNamed: frame.isNamed
	}));
	for (const frame of order) {
		const node = nodes.get(frame);
		for (const child of frame.children) node.addChild(nodes.get(child));
	}
	return nodes.get(root);
}
//#endregion
//#region src/parse.ts
function parse(source, options = {}) {
	const budget = new ParseBudget(options);
	try {
		const parser = new Parser(source, budget);
		return {
			ok: true,
			rootNode: materialize(parser.parseProgram(), source),
			hasError: parser.hasError
		};
	} catch (error) {
		if (error instanceof Aborted) return {
			ok: false,
			reason: "aborted"
		};
		const root = new SyntaxNodeBuilder({
			type: "program",
			source,
			startIndex: 0,
			endIndex: source.length
		});
		root.addChild(new SyntaxNodeBuilder({
			type: "ERROR",
			source,
			startIndex: 0,
			endIndex: source.length
		}));
		return {
			ok: true,
			rootNode: root,
			hasError: true
		};
	}
}
//#endregion
export { Aborted, DECLARATION_COMMAND_KEYWORDS, DEFAULT_MAX_NODES, DEFAULT_TIMEOUT_MS, EXPRESSION_OPERATORS, EXPRESSION_PRECEDENCE, FILE_REDIRECT_OPERATORS, ParseBudget, RESERVED_WORDS, SPECIAL_VARIABLES, SPECIAL_VARIABLE_CHARS, SyntaxNodeBuilder, UNSET_COMMAND_KEYWORDS, createNode, descendantsOfType, parse };
