module ccu::lsp::position_test;
import ccu::lsp;

// "é" is 2 bytes / 1 UTF-16 unit, "😀" is 4 bytes / 2 units.
const String TEXT = "aé😀b\nxy\n";

fn void utf8_offsets() @test
{
	lsp::position_utf16 = false;
	test::eq(lsp::position_to_offset(TEXT, 0, 3), 3);
	test::eq(lsp::position_to_offset(TEXT, 0, 7), 7);
	test::eq(lsp::position_to_offset(TEXT, 0, 99), 8);
	test::eq(lsp::position_to_offset(TEXT, 1, 1), 10);
	test::eq(lsp::position_to_offset(TEXT, 5, 0), TEXT.len);
	lsp::position_utf16 = true;
}

fn void utf16_offsets() @test
{
	lsp::position_utf16 = true;
	test::eq(lsp::position_to_offset(TEXT, 0, 2), 3);
	test::eq(lsp::position_to_offset(TEXT, 0, 4), 7);
	test::eq(lsp::position_to_offset(TEXT, 0, 5), 8);
	test::eq(lsp::position_to_offset(TEXT, 2, 0), TEXT.len);
}

fn void offsets_to_positions() @test
{
	lsp::position_utf16 = true;
	test::eq(lsp::offset_to_position(TEXT, 7).character, 4);
	test::eq(lsp::offset_to_position(TEXT, 10).line, 1);
	test::eq(lsp::offset_to_position(TEXT, 10).character, 1);
	lsp::position_utf16 = false;
	test::eq(lsp::offset_to_position(TEXT, 7).character, 7);
	test::eq(lsp::offset_to_position(TEXT, TEXT.len).line, 2);
	lsp::position_utf16 = true;
}
