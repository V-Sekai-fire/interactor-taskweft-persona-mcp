import LeanSlang

/-!
Fragment-shader form of the fingerprint kernel: the same luminance
computation as `Fingerprint`, as a fragment pass over an 8×8 render
target — the WebGL2 degradation of the compute kernel.
-/

namespace PortraitGuesser

open LeanSlang

/-- The fragment fingerprint kernel. -/
def fingerprintFrag : SlangShaderModule :=
  { globals :=
      [⟨"tex", .named "Texture2D<float4>", Semantic.none, some 0, some 0, .qIn⟩]
  , functions := [ {
      attrs  := [.shaderFragment]
      name   := "main"
      params :=
        [⟨"color", .vec .float 4, Semantic.svTarget, none, none, .qInOut⟩]
      body   :=
        [ .declInit (.vec .float 4) "c"
            (.method (.var "tex") "Load"
              [ .call "int3"
                  [ .call "uint" [ .bin "*" (.member (.var "color") "x") (.litFloat 8.0) ]
                  , .call "uint" [ .bin "*" (.member (.var "color") "y") (.litFloat 8.0) ]
                  , .litUint 0 ] ])
        , .assign (.var "color")
            (.call "float4"
              [ .call "dot"
                  [ .call "float3" [ .litFloat 0.299, .litFloat 0.587, .litFloat 0.114 ]
                  , .call "float3" [ .member (.var "c") "x", .member (.var "c") "y", .member (.var "c") "z" ] ]
              , .litFloat 0.0, .litFloat 0.0, .litFloat 1.0 ])
        , .ret none
        ] } ] }

end PortraitGuesser
