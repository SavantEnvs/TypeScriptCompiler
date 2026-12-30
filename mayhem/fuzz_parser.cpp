// libFuzzer harness: TypeScript scanner + parser (ts-new-parser), no MLIR dependency.
// Entry point is the parser's own: ts::Parser::parseSourceFile(fileName, text, target), then a full
// AST walk (forEachChild), exactly as upstream's parser_run.cpp does.
#include <cstddef>
#include <cstdint>
#include <exception>
#include <stdexcept>
#include <string>

#include "file_helper.h"
#include "parser.h"
#include "utilities.h"

using namespace ts;

static std::string g_name;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
    // The parser takes wide text; upstream converts UTF-8 input with ctow(), which throws
    // std::range_error on malformed UTF-8. Such input is not text: reject it.
    std::string bytes(reinterpret_cast<const char *>(data), size);
    std::wstring text;
    try
    {
        text = ctow(bytes.c_str());
    }
    catch (const std::range_error &)
    {
        return -1;
    }

    ts::Parser parser;
    auto sourceFile = parser.parseSourceFile(S("fuzz.ts"), text.c_str(), ScriptTarget::Latest);

    ts::FuncT<> visitNode;
    ts::ArrayFuncT<> visitArray;
    visitNode = [&](ts::Node child) -> ts::Node {
        parser.getLineAndCharacterOfPosition(sourceFile, child->pos);
        ts::forEachChild(child, visitNode, visitArray);
        return undefined;
    };
    visitArray = [&](ts::NodeArray<ts::Node> array) -> ts::Node {
        for (auto node : array)
        {
            visitNode(node);
        }
        return undefined;
    };
    ts::forEachChild(sourceFile.as<ts::Node>(), visitNode, visitArray);
    return 0;
}
