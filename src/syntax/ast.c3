module csq::syntax;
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

struct DocParam
{
	String name;
	Span span;      // the whole @param line(s)
}

<*
 A doc contract. Contract expressions are kept as source ranges.
*>
struct Doc
{
	Span span;
	Span text;                // the description before the first @ line
	List{DocParam} params;
	List{Span} requires;      // the text after @require
	List{Span} ensures;
	Span returns;             // the text after @return, len 0 if none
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
	Span value;           // unparsed: initializer, alias target, enum associated values, default argument, body
	Doc* doc;
	List{Decl*} params;   // function, macro and enum parameters
	List{Decl*} children; // members, enum values, faults, interface methods
	List{Attr} attrs;
	List{String} generics;
	List{TypeRef} interfaces;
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
