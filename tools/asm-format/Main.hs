{-# LANGUAGE LambdaCase #-}

-- | Formatter for ACME (6502/C64) assembler sources.
--
-- Rules:
--
-- 1. Labels (@name:@, @.name:@) always start at column 0.
--
-- 2. Label definitions (@name = value@, @* = value@) always start at column 0.
--
-- 3. An assignment @=@ is surrounded by exactly one space on each side:
--    @a = b@. The comparison operators @==@, @!=@, @<>@, @<=@ and @>=@ are
--    left alone, and @;@ comments as well as @"..."@ / @'...'@ literals are
--    never touched.
--
-- Indentation of instruction lines is preserved as the author wrote it.
module Main (main) where

import Control.Exception (evaluate)
import Data.Char (isAlpha, isDigit)
import Data.List (isPrefixOf)
import System.Environment (getArgs)
import System.Exit (ExitCode (ExitFailure, ExitSuccess), exitWith)
import System.IO
  ( hPutStrLn
  , hSetNewlineMode
  , noNewlineTranslation
  , stderr
  , stdin
  , stdout
  )

-- ----------------------------------------------------------------- lexing ---

-- | Horizontal whitespace: the only thing we ever reflow.
isHoriz :: Char -> Bool
isHoriz c = c == ' ' || c == '\t'

-- | ACME identifiers, including the @.@-prefixed macro/zone locals.
isIdentStart :: Char -> Bool
isIdentStart c = isAlpha c || c == '_' || c == '.'

isIdentBody :: Char -> Bool
isIdentBody c = isAlpha c || isDigit c || c == '_' || c == '.'

-- | Split a line into code and the @;@ comment (comment marker included).
-- A @;@ inside a string literal does not start a comment.
splitComment :: String -> (String, String)
splitComment = go ""
  where
    go acc [] = (reverse acc, [])
    go acc s@(c:cs)
      | c == ';' = (reverse acc, s)
      | c == '"' || c == '\'' =
          let (lit, rest) = splitLiteral s
          in go (reverse lit ++ acc) rest
      | otherwise = go (c : acc) cs

-- | Take a quoted literal (including both quotes) off the front of a string.
-- An unterminated literal stops before the end of the line.
splitLiteral :: String -> (String, String)
splitLiteral [] = ([], [])
splitLiteral (q:cs) = scan [q] cs
  where
    scan acc [] = (acc, [])
    scan acc ('\\' : e : rest) = scan (acc ++ ['\\', e]) rest
    scan acc ('\\' : []) = (acc ++ "\\", [])
    scan acc (c : rest)
      | c == q = (acc ++ [q], rest)
      | otherwise = scan (acc ++ [c]) rest

-- ------------------------------------------------------- line classification --

data Kind
  = Label -- ^ @name:@
  | Definition -- ^ @name = value@ or @* = value@
  | Plain -- ^ instruction, directive, comment, ...

classify :: String -> Kind
classify line = case dropWhile isHoriz line of
  ('*' : rest)
    | isAssign rest -> Definition
  (c : rest)
    | isIdentStart c ->
        case dropWhile isHoriz (dropWhile isIdentBody rest) of
          (':' : _) -> Label
          rest'
            | isAssign rest' -> Definition
          _ -> Plain
  _ -> Plain
  where
    isAssign ('=' : r) = take 1 r /= "="
    isAssign _ = False

-- ------------------------------------------------------------ reformatting --

formatLine :: String -> String
formatLine line =
  normaliseEquals (deindent kind code) ++ comment
  where
    (code, comment) = splitComment line
    kind = classify code
    deindent k = case k of
      Label -> dropWhile isHoriz
      Definition -> dropWhile isHoriz
      Plain -> id

-- | Put exactly one space on each side of every assignment @=@.
-- Accumulates in reverse so trimming the run before @=@ is cheap.
normaliseEquals :: String -> String
normaliseEquals = reverse . go [] Nothing
  where
    go acc _ [] = acc
    go acc prev s@(c : cs)
      | c == '"' || c == '\'' =
          let (lit, rest) = splitLiteral s
          in go (reverse lit ++ acc) (Just (last lit)) rest
      | c == '=' && not (isComparison prev next) =
          let rest = dropWhile isHoriz cs
              emitted = if null rest then "= " else " = "
          in go (emitted ++ dropWhile isHoriz acc) (Just '=') rest
      | otherwise = go (c : acc) (Just c) cs
      where
        next = case cs of
          (x : _) -> Just x
          [] -> Nothing
    -- @=@ that belongs to a comparison operator rather than an assignment
    isComparison prev next =
      prev `elem` [Just '=', Just '<', Just '>', Just '!']
        || next `elem` [Just '=', Just '<']

-- ------------------------------------------------------------ line endings --

data EOL = LF | CRLF | None

splitLines :: String -> [(String, EOL)]
splitLines [] = []
splitLines s = case break (== '\n') s of
  (a, []) -> [(dropCR a, None)]
  (a, _ : rest) -- the remainder, when non-empty, always starts with the '\n'
    | not (null a) && last a == '\r' -> (dropCR a, CRLF) : splitLines rest
    | otherwise -> (a, LF) : splitLines rest
  where
    dropCR a = if not (null a) && last a == '\r' then init a else a

joinLines :: [(String, EOL)] -> String
joinLines = concatMap
  (\case
     (c, LF) -> c ++ "\n"
     (c, CRLF) -> c ++ "\r\n"
     (c, None) -> c
  )

formatSource :: String -> String
formatSource = joinLines . map (\(c, e) -> (formatLine c, e)) . splitLines

-- --------------------------------------------------------------------- cli --

usage :: String
usage = unlines
  [ "usage: asm-format [--check] FILE..."
  , "       asm-format [--check] - < FILE"
  , ""
  , "Reformat ACME assembler sources in place."
  , ""
  , "  labels and 'name = value' definitions are moved to column 0"
  , "  assignment '=' is single-spaced:  a = b"
  , ""
  , "options:"
  , "  --check   do not write; exit 1 if any file would change"
  , "  -         read stdin, write the result to stdout"
  , "  --help    show this text"
  ]

main :: IO ()
main = do
  mapM_ (\h -> hSetNewlineMode h noNewlineTranslation) [stdin, stdout, stderr]
  args <- getArgs
  let check = "--check" `elem` args
      targets = filter (not . isFlag) args
  if any (`elem` ["--help", "-h"]) args
    then putStr usage
    else case targets of
      [] -> putStr usage >> exitWith (ExitFailure 2)
      ts -> do
        dirty <- mapM (process check) ts
        exitWith (if check && or dirty then ExitFailure 1 else ExitSuccess)
  where
    isFlag a = a /= "-" && "-" `isPrefixOf` a

-- | Format one target; "-" means stdin to stdout.
process :: Bool -> FilePath -> IO Bool
process _ "-" = do
  src <- getContents
  let out = formatSource src
  putStr out
  pure (out /= src)
process check path = formatFile check path


-- | readFile is lazy: GHC keeps the (locked) handle open until the string is
-- consumed, so drain it before writing the same path back.
readFileStrict :: FilePath -> IO String
readFileStrict path = do
  src <- readFile path
  _ <- evaluate (length src)
  pure src

formatFile :: Bool -> FilePath -> IO Bool
formatFile check path = do
  src <- readFileStrict path
  let out = formatSource src
  if out == src
    then pure False
    else do
      if check
        then hPutStrLn stderr ("would reformat: " ++ path)
        else do
          writeFile path out
          putStrLn ("reformatted: " ++ path)
      pure True
