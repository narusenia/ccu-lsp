module ccu::syntax;
import std::collections::list, std::core::mem::allocators;

<*
 A byte range of the source.
*>
struct Span
{
	uint start;
	uint len;
}

fn uint Span.end(self) @inline => self.start + self.len;

enum DeclKind
{
	MODULE,
	IMPORT,
	FUNC,
	MACRO,
	STRUCT,
	UNION,
	BITSTRUCT,
	INTERFACE,
	ENUM,
	CONSTSET,
	FAULT,
	TYPEDEF,
	ALIAS,
	ALIAS_MODULE,
	ATTRDEF,
	CONST,
	VAR,
	MEMBER,
	ENUM_VALUE,
	PARAM,
	BODY_PARAM,
	CT_DIRECTIVE,   // top-level $assert, $error, $echo, $include, $exec, $expand
}

enum Visibility
{
	DEFAULT,
	PUBLIC,
	PRIVATE,
	LOCAL,
}

<*
 A type as written. Only the base name is resolved syntactically;
 suffixes (pointer, array, generic arguments) are in `span`.
*>
struct TypeRef
{
	Span span;      // len 0: no type
	String path;    // `std::io` of `std::io::File`, or ""
	String name;    // base name: `File`, `int`, `$Type`; "" for $typeof(...)
	bool optional;  // ends in `?`
}

struct Attr
{
	String name;    // with the @, without a path
	Span span;
	Span args;      // the parenthesized arguments, len 0 if none
}

<*
 The `[in]`, `[&inout]` etc. of a `@param`.
*>
enum ParamModifier : char
{
	NONE,
	IN,
	OUT,
	INOUT,
	OWN,
	INIT,
	DROP,
}

struct DocParam
{
	String name;              // "" for `...`
	Span span;                // the whole @param line(s)
	Span name_span;
	Span description;         // the string(s), len 0 if none
	ParamModifier modifier;
	bool by_ref;              // `[&in]`
}

<*
 A `@require` or `@ensure` line.
*>
struct DocContract
{
	Span span;                // the text after the directive
	List{Expr*} exprs;        // `return` in @ensure is an IDENT
	Span message;             // the string(s) after ':', len 0 if none
	String param;             // `x` of `@require [x] ...`, or ""
}

<*
 A doc contract. Lines that fail to parse keep their spans.
*>
struct Doc
{
	Span span;
	Span text;                // the description before the first @ line
	List{DocParam} params;
	List{DocContract} requires;
	List{DocContract} ensures;
	Span returns;             // the text after @return, len 0 if none
	List{Expr*} faults;       // the faults of `@return? A, B`
	bool pure;
	bool deprecated;
}

struct Decl
{
	DeclKind kind;
	Visibility visibility;
	bool is_extern;
	bool is_inline;       // inline member, typedef or constset
	bool is_vararg;       // variadic parameter
	String name;          // "" for anonymous members
	Span name_span;
	Span span;            // the whole declaration, from its doc contract if any
	TypeRef type;         // variable, member, parameter or constant type; return type; typedef, enum or bitstruct base
	TypeRef parent;       // method receiver type
	Span value;           // unparsed: bitstruct bit range, attrdef attributes, module alias path, top-level `$assert` etc.
	Expr* init;           // initializer, default argument, alias target expression, enum associated values, constset value
	Stmt* body;           // function, macro and lambda body
	bool is_ref;          // `&name`: parameter or foreach variable taken by reference
	Doc* doc;
	List{Decl*} params;   // function, macro and enum parameters
	List{Decl*} children; // members, enum values, faults, interface methods
	List{Attr} attrs;
	List{String} generics;
	List{TypeRef} interfaces;
}

enum ExprKind : char
{
	IDENT,          // name, path (`foo`, `FOO`, `@foo`, `std::io::printn`)
	CT_IDENT,       // name: `$foo`
	HASH_IDENT,     // name: `#foo`
	BUILTIN,        // name: `$$foo`
	VAARG,          // `$vaarg`, usually followed by `[i]` or `.len`
	LITERAL,        // op: INTEGER, REAL, STRING, CHAR_LITERAL, BYTES, TRUE, FALSE or NULL
	TYPE,           // type: `int`, `Foo*`, `List{int}`, `$Typeof(x)`
	TYPE_PROPERTY,  // left::name with left a TYPE: `Foo::size`, `int::typeid`
	UNARY,          // op left: `-x`, `&x`, `*p`, `!b`, `~x`, `++i`, `!!x`, `&&x`; `^i` in subscripts
	POST_UNARY,     // left op: `i++`, `i--`, `f()!` (rethrow), `f()!!` (force unwrap), `FAULT~`
	BINARY,         // left op right, including assignments, `??`, `&&&`, `|||` and `+++`
	TERNARY,        // left ? right : third; `left ?: third` (op ELVIS, right null); `???` (op CT_TERNARY)
	GROUP,          // ( left )
	CAST,           // (type) left
	CALL,           // left(list) with an optional trailing body and body arguments (decl, a BODY_PARAM)
	SUBSCRIPT,      // left[right], right a RANGE for slices; op DOT for `left.[right]`; left null in a designator
	RANGE,          // left .. right (op DOTDOT) or left : right (op COLON); either side may be null
	ACCESS,         // left.right, right usually an IDENT; left null in a designator
	GENERIC,        // left{list}: `foo{int}`
	INITIALIZER,    // {list}; type set for compound literals: `(Foo){ ... }`, `Foo{int}{ ... }`
	DESIGNATOR,     // list = right, list holding ACCESS and SUBSCRIPT elements: `.x = 1`, `[0..2] = 3`
	NAMED_ARG,      // name: right, or left: right for `$eval(x): value`
	SPLAT,          // ...left
	LAMBDA,         // decl: a FUNC with params and body
	CT_CALL,        // op(list): $defined, $eval, $embed, $feat, $feature, $reflect, $stringify, lengthof
	DECL,           // decl: a declaration in a condition, a for initializer or $defined
	TRY,            // try left, or try decl (`try int x = f()`, decl.init holds `f()`)
	CATCH,          // catch list, or catch decl = list
	LIST,           // list: comma separated conditions, for initializers or increments
}

struct Expr
{
	ExprKind kind;
	TokenKind op;
	Span span;
	String name;
	String path;
	Expr* left;
	Expr* right;
	Expr* third;
	TypeRef* type;
	Decl* decl;
	Stmt* body;
	List{Expr*} list;
}

enum StmtKind : char
{
	COMPOUND,       // { stmts }
	EXPR,           // expr;
	DECLARE,        // decls: local variables and constants
	NOP,            // ;
	RETURN,         // return expr?;
	IF,             // if label? (expr) body else else_body
	WHILE,          // while label? (expr) body
	DO,             // do label? body while (expr); expr null without `while`
	FOR,            // for label? (init; expr; incr) body
	FOREACH,        // foreach label? (decls : expr) body; op FOREACH_R for foreach_r
	SWITCH,         // switch label? (expr)? { stmts: CASE and DEFAULT }
	CASE,           // case expr: stmts; expr is a RANGE for `case a..b`; op CT_CASE for `$case`
	DEFAULT,        // default: stmts; op CT_DEFAULT for `$default`
	DEFER,          // defer body; op TRY or CATCH; decls holds `err` of `defer (catch err)`
	BREAK,          // break label?;
	CONTINUE,       // continue label?;
	NEXTCASE,       // nextcase label? expr?; op DEFAULT for `nextcase default`
	ASSERT,         // assert(expr, args...);
	ASM,            // asm block, kept as a span
	CT_IF,          // $if expr: body $else else_body $endif (both COMPOUND)
	CT_FOR,         // $for init; expr; incr: body $endfor
	CT_FOREACH,     // $foreach decls : expr: body $endforeach
	CT_SWITCH,      // $switch expr?: stmts $endswitch
	CT_ASSERT,      // $assert expr : args;
	CT_ERROR,       // $error args;
	CT_ECHO,        // $echo expr;
	CT_EXPAND,      // $expand(expr);
}

struct Stmt
{
	StmtKind kind;
	TokenKind op;
	Span span;
	Span label;          // `FOO` of `while FOO: (...)` or `break FOO;`, len 0 if none
	Expr* expr;
	Expr* init;
	Expr* incr;
	Stmt* body;
	Stmt* else_body;
	List{Stmt*} stmts;
	List{Decl*} decls;
	List{Expr*} args;
}

<*
 The syntax tree of one source. Everything, including the copy of the source,
 lives in `arena` (ADR-0004); free it with `free()`.
*>
struct Ast
{
	DynamicArenaAllocator arena;
	String src;
	Lexed lexed;
	List{Decl*} decls;
	List{SyntaxError} errors;   // lexer errors, then parser errors
}

fn void Ast.free(&self)
{
	self.arena.free();
	free(self);
}

<*
 The source text of a span.
*>
fn String Ast.text(&self, Span span) @inline => self.src[span.start:span.len];
