import tiktoken
>>     2
>>     3     def split_text_into_chunks(text: str, max_tokens: int, encoding_name: str = "cl100k_base", overlap_tokens: int = 0) ->
>>       list[str]:
>>     4         """
>>     5         Splits a given text into chunks, ensuring each chunk does not exceed max_tokens.
>>     6         Uses tiktoken for accurate token counting.
>>     7
>>     8         Args:
>>     9             text: The input text to split.
>>    10             max_tokens: The maximum number of tokens allowed per chunk.
>>    11             encoding_name: The tiktoken encoding to use (e.g., "cl100k_base" for GPT-4/GPT-3.5).
>>    12             overlap_tokens: Number of tokens to overlap between consecutive chunks to maintain context.
>>    13                             Must be less than max_tokens.
>>    14
>>    15         Returns:
>>    16             A list of text chunks.
>>    17         """
>>    18         if max_tokens <= 0:
>>    19             raise ValueError("max_tokens must be a positive integer.")
>>    20         if overlap_tokens < 0:
>>    21             raise ValueError("overlap_tokens cannot be negative.")
>>    22         if overlap_tokens >= max_tokens and len(tiktoken.get_encoding(encoding_name).encode(text)) > max_tokens:
>>    23             raise ValueError("overlap_tokens must be less than max_tokens for texts larger than one chunk.")
>>    24
>>    25         encoding = tiktoken.get_encoding(encoding_name)
>>    26         tokens = encoding.encode(text)
>>    27
>>    28         chunks = []
>>    29         current_start_index = 0
>>    30
>>    31         while current_start_index < len(tokens):
>>    32             current_end_index = min(current_start_index + max_tokens, len(tokens))
>>    33             chunk_tokens = tokens[current_start_index:current_end_index]
>>    34
>>    35             chunks.append(encoding.decode(chunk_tokens))
>>    36
>>    37             if current_end_index == len(tokens):
>>    38                 break # Reached the end of the text
>>    39
>>    40             # Move the start index for the next chunk, ensuring at least 1 token advancement
>>    41             current_start_index += max(1, max_tokens - overlap_tokens)
>>    42
>>    43         return chunks
>>    44
>>    45     # --- Exemple d'ús ---
>>    46     if __name__ == "__main__":
>>    47         long_text = "Aquesta és una frase molt llarga que necessita ser dividida en trossos més petits per poder ser
>>       processada per un model de llenguatge amb un límit de tokens. És important que els trossos mantinguin el context tant com
>>       sigui possible per no perdre informació rellevant. La superposició pot ajudar a això. Aquesta és la segona frase. I aquesta
>>       és la tercera frase, que també és bastant llarga i podria ser tallada si no som curosos amb la divisió. Finalment, un petit
>>       paràgraf per acabar el text de prova."
>>    48
>>    49         print("--- Exemple 1: Sense superposició ---")
>>    50         text_chunks_no_overlap = split_text_into_chunks(long_text, max_tokens=30)
>>    51         for i, chunk in enumerate(text_chunks_no_overlap):
>>    52             print(f"Chunk {i+1} ({len(tiktoken.get_encoding('cl100k_base').encode(chunk))} tokens): {chunk[:50]}...")
>>    53
>>    54         print("\n--- Exemple 2: Amb superposició (10 tokens) ---")
>>    55         text_chunks_with_overlap = split_text_into_chunks(long_text, max_tokens=30, overlap_tokens=10)
>>    56         for i, chunk in enumerate(text_chunks_with_overlap):
>>    57             print(f"Chunk {i+1} ({len(tiktoken.get_encoding('cl100k_base').encode(chunk))} tokens): {chunk[:50]}...")
>>    58
>>    59         print("\n--- Exemple 3: Text més petit que el límit de tokens ---")
>>    60         short_text = "Aquesta és una frase curta."
>>    61         short_chunks = split_text_into_chunks(short_text, max_tokens=50)
>>    62         for i, chunk in enumerate(short_chunks):
>>    63             print(f"Chunk {i+1} ({len(tiktoken.get_encoding('cl100k_base').encode(chunk))} tokens): {chunk}")
>>    64
>>    65         print("\n--- Exemple 4: Cas límit - superposició propera al màxim de tokens ---")
>>    66         edge_case_text = "Aquesta és una frase molt llarga per provar l'overlap."
>>    67         edge_case_chunks = split_text_into_chunks(edge_case_text, max_tokens=10, overlap_tokens=9)
>>    68         for i, chunk in enumerate(edge_case_chunks):
>>    69             print(f"Chunk {i+1} ({len(tiktoken.get_encoding('cl100k_base').encode(chunk))} tokens): {chunk[:50]}..."