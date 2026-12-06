import Foundation
import Testing
@testable import FaceCheck

@Suite("Identity document result")
struct IdentityDocumentResultTests {

    @Test("decodes model E-J, typed OCR and signature evidence")
    func decodesStructuredResult() throws {
        let data = Data(#"""
        {
          "version":1,
          "status":"complete",
          "model":"H",
          "modelConfidence":0.94,
          "faceSimilarity":0.91,
          "ocr":{
            "curp":{"value":"GOCB900101HJCLRL09","confidence":0.97,"side":"front","valid":true},
            "cic":{"value":"123456789","confidence":0.95,"side":"back","valid":true},
            "claveElector":null,"nombre":null,"fechaNacimiento":null,"sexo":null,
            "domicilio":null,"seccion":null,"vigencia":null
          },
          "signatureAvailable":true,
          "warnings":["INE_OCR_PARTIAL"],
          "validatedAt":"2026-09-04T19:02:00Z"
        }
        """#.utf8)

        let result = try JSONDecoder().decode(IdentityDocumentResult.self, from: data)
        #expect(result.model == .h)
        #expect(result.ocr.curp?.side == .front)
        #expect(result.ocr.cic?.value == "123456789")
        #expect(result.signatureAvailable)
        #expect(result.warnings == [.ocrPartial])
    }

    @Test("attach response keeps legacy fields and adds the validated document")
    func decodesInsideEnrollResult() throws {
        let data = Data(#"""
        {
          "enrolled":true,"subjectId":"subject_ine","mode":"test","ineEnrolled":true,
          "documentStatus":"complete",
          "identityDocument":{
            "version":1,"status":"complete","model":"J","modelConfidence":0.92,
            "faceSimilarity":0.9,
            "ocr":{"curp":null,"cic":null,"claveElector":null,"nombre":null,"fechaNacimiento":null,"sexo":null,"domicilio":null,"seccion":null,"vigencia":null},
            "signatureAvailable":false,"warnings":["INE_SIGNATURE_NOT_FOUND"],
            "validatedAt":"2026-09-04T19:02:00Z"
          }
        }
        """#.utf8)

        let result = try JSONDecoder().decode(EnrollResult.self, from: data)
        #expect(result.ineEnrolled)
        #expect(result.identityDocument?.model == .j)
    }
}
