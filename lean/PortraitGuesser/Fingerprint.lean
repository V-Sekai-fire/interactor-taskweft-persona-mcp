import LeanSlang

/-! Fingerprint kernel: one thread per cell of an 8x8 luminance grid.
    Emitted by `lake exe emit_fingerprint` to `fingerprint.slang`, then
    compiled with slangc to WGSL (WebGPU) and GLSL (WebGL2 fallback).
    The histogram over the 64 luminance values is computed on the CPU
    from this kernel's output — no second shader. -/

namespace PortraitGuesser.Fingerprint

open LeanSlang

def shader : SlangShaderModule :=
  { globals :=
      [ ⟨"tex", .named "Texture2D<float4>", Semantic.none, some 0, some 0, .qIn⟩
      , ⟨"out", .rwBuf (.scalar .float), Semantic.none, some 1, some 0, .qIn⟩ ]
  , functions := [ {
      attrs := [.shaderCompute, .numthreads 8 8 1]
      name := "main"
      params := [⟨"tid", .vec .uint 3, .svDispatchThreadId, none, none, .qIn⟩]
      body :=
        [ .declInit (.vec .float 4) "c"
            (.method (.var "tex") "Load"
              [ .call "int3"
                  [ .member (.var "tid") "x", .member (.var "tid") "y", .litUint 0 ] ])
        , .declInit (.scalar .float) "lum"
            (.call "dot"
              [ .call "float3" [ .litFloat 0.299, .litFloat 0.587, .litFloat 0.114 ]
              , .call "float3"
                  [ .member (.var "c") "x", .member (.var "c") "y", .member (.var "c") "z" ] ])
        , .assign (.index (.var "out")
              (.bin "+" (.bin "*" (.member (.var "tid") "y") (.litUint 8))
                        (.member (.var "tid") "x")))
            (.var "lum")
        , .ret none
        ] } ] }

end PortraitGuesser.Fingerprint
