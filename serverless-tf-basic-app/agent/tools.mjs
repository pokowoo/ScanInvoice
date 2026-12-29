import { GetObjectCommand } from "@aws-sdk/client-s3";
import { PutCommand } from "@aws-sdk/lib-dynamodb";

const US_STATES = new Set(("AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO " +
  "MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY").split(" "));

// Pure function, no AWS calls, so it is easy to unit test.
export function validateAddressFormat({ street, city, state, postalCode }) {
  const problems = [];
  if (!street) problems.push("street is missing");
  if (!city) problems.push("city is missing");
  if (!US_STATES.has(String(state).toUpperCase())) problems.push(`state "${state}" is not a USPS state code`);
  if (!/^\d{5}(-\d{4})?$/.test(String(postalCode))) problems.push(`postalCode "${postalCode}" is not a 5-digit ZIP`);
  return { valid: problems.length === 0, problems };
}

const addressSchema = {
  type: "object",
  properties: {
    name: { type: "string" },
    street: { type: "string" },
    city: { type: "string" },
    state: { type: "string" },
    postalCode: { type: "string" },
  },
  required: ["street", "city", "state", "postalCode"],
};

// Each tool has a spec (what the model sees) and a run function (what the code does).
export function createTools({ s3, ddb, bucket, table, documentId }) {
  return {
    read_document: {
      spec: {
        name: "read_document",
        description: "Returns the image of the document being processed.",
        inputSchema: { json: { type: "object", properties: {} } },
      },
      run: async () => {
        const obj = await s3.send(new GetObjectCommand({ Bucket: bucket, Key: `${documentId}.jpg` }));
        const bytes = await obj.Body.transformToByteArray();
        return [{ image: { format: "jpeg", source: { bytes } } }];
      },
    },
    validate_address_format: {
      spec: {
        name: "validate_address_format",
        description: "Checks that an address has a street, city, USPS state code, and 5-digit ZIP.",
        inputSchema: { json: addressSchema },
      },
      run: async (input) => [{ json: validateAddressFormat(input) }],
    },
    save_address: {
      spec: {
        name: "save_address",
        description: "Saves the final address for this document.",
        inputSchema: { json: addressSchema },
      },
      run: async (input) => {
        const item = { documentId, ...input, savedAt: new Date().toISOString() };
        await ddb.send(new PutCommand({ TableName: table, Item: item }));
        return [{ json: { saved: true } }];
      },
    },
  };
}
